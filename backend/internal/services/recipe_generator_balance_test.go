package services

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestGenerateAsksForTwoOfEachSection(t *testing.T) {
	var prompts []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var request generationRequest
		if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
			t.Errorf("decode request: %v", err)
			return
		}
		content, _ := request.Messages[len(request.Messages)-1].Content.(string)
		prompts = append(prompts, content)

		recipes := []map[string]any{
			recipePayload("Eggs Only", []string{"eggs"}),
		}
		if len(prompts) > 1 {
			recipes = []map[string]any{
				recipePayload("Eggs Two", []string{"eggs"}),
				recipePayload("Cheese Omelette", []string{"eggs", "cheddar cheese"}),
				recipePayload("Tomato Eggs", []string{"eggs", "tomatoes"}),
			}
		}
		raw, err := json.Marshal(map[string]any{"recipes": recipes})
		if err != nil {
			t.Errorf("marshal recipes: %v", err)
			return
		}
		response := map[string]any{
			"choices": []any{
				map[string]any{
					"message": map[string]any{"content": string(raw)},
				},
			},
		}
		_ = json.NewEncoder(w).Encode(response)
	}))
	defer server.Close()

	generator := &DeepSeekRecipeGenerator{
		apiKey:  "test-key",
		baseURL: server.URL,
		model:   "test-model",
		client:  server.Client(),
	}
	result, err := generator.Generate(context.Background(), []string{"eggs"}, nil, DefaultRecipeLimit)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Recipes) != 4 {
		t.Fatalf("expected 4 recipes, got %d: %+v", len(result.Recipes), result.Recipes)
	}
	ready, missing := ClassifyGeneratedRecipes(result.Recipes, []string{"eggs"})
	if len(ready) != 2 || len(missing) != 2 {
		t.Fatalf("expected 2 ready and 2 missing, got %d and %d: %+v", len(ready), len(missing), result.Recipes)
	}
	if len(prompts) != 2 {
		t.Fatalf("expected a top-up request, got %d requests", len(prompts))
	}
	if !strings.Contains(prompts[0], "2 ready-to-make recipes") || !strings.Contains(prompts[0], "2 missing-a-few-ingredients recipes") {
		t.Fatalf("first prompt is not balanced: %s", prompts[0])
	}
	if !strings.Contains(prompts[1], "1 ready-to-make recipes") || !strings.Contains(prompts[1], "2 missing-a-few-ingredients recipes") {
		t.Fatalf("top-up prompt has wrong counts: %s", prompts[1])
	}
}

func TestGenerateForSectionRequestsOnlyThatSection(t *testing.T) {
	var prompt string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var request generationRequest
		if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
			t.Errorf("decode request: %v", err)
			return
		}
		prompt, _ = request.Messages[len(request.Messages)-1].Content.(string)
		raw, err := json.Marshal(map[string]any{"recipes": []map[string]any{
			recipePayload("Cheese Omelette", []string{"eggs", "cheddar cheese"}),
		}})
		if err != nil {
			t.Errorf("marshal recipes: %v", err)
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{
			"choices": []any{
				map[string]any{"message": map[string]any{"content": string(raw)}},
			},
		})
	}))
	defer server.Close()

	generator := &DeepSeekRecipeGenerator{
		apiKey:  "test-key",
		baseURL: server.URL,
		model:   "test-model",
		client:  server.Client(),
	}
	result, err := generator.GenerateForSection(context.Background(), []string{"eggs"}, nil, SectionNeedToBuy)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Recipes) != 1 {
		t.Fatalf("expected 1 extra recipe, got %d: %+v", len(result.Recipes), result.Recipes)
	}
	ready, missing := ClassifyGeneratedRecipes(result.Recipes, []string{"eggs"})
	if len(ready) != 0 || len(missing) != 1 {
		t.Fatalf("expected only a missing recipe, got %d ready and %d missing", len(ready), len(missing))
	}
	if !strings.Contains(prompt, "1 missing-a-few-ingredients recipes") {
		t.Fatalf("prompt did not target the missing section: %s", prompt)
	}
	if strings.Contains(prompt, "ready-to-make recipes") {
		t.Fatalf("prompt should not ask for ready recipes: %s", prompt)
	}
}

func TestGenerateKeepsMissingRecipesBeyondTheFirstTarget(t *testing.T) {
	var requests int
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		requests++
		recipes := []map[string]any{
			recipePayload("Ready One", []string{"eggs"}),
			recipePayload("Ready Two", []string{"eggs"}),
			recipePayload("Ready Three", []string{"eggs"}),
			recipePayload("Ready Four", []string{"eggs"}),
			recipePayload("Missing One", []string{"eggs", "feta cheese"}),
			recipePayload("Missing Two", []string{"eggs", "butter"}),
		}
		raw, err := json.Marshal(map[string]any{"recipes": recipes})
		if err != nil {
			t.Errorf("marshal recipes: %v", err)
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{
			"choices": []any{
				map[string]any{"message": map[string]any{"content": string(raw)}},
			},
		})
	}))
	defer server.Close()

	generator := &DeepSeekRecipeGenerator{
		apiKey:  "test-key",
		baseURL: server.URL,
		model:   "test-model",
		client:  server.Client(),
	}
	result, err := generator.Generate(context.Background(), []string{"eggs"}, nil, DefaultRecipeLimit)
	if err != nil {
		t.Fatal(err)
	}
	ready, missing := ClassifyGeneratedRecipes(result.Recipes, []string{"eggs"})
	if len(ready) != 2 || len(missing) != 2 {
		t.Fatalf("expected 2 ready and 2 missing, got %d and %d: %+v", len(ready), len(missing), result.Recipes)
	}
	if requests != 1 {
		t.Fatalf("expected one request when both sections are already covered, got %d", requests)
	}
}

func TestGenerateRetriesMissingSectionWithStrictCandidates(t *testing.T) {
	var prompts []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var request generationRequest
		if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
			t.Errorf("decode request: %v", err)
			return
		}
		prompt, _ := request.Messages[len(request.Messages)-1].Content.(string)
		prompts = append(prompts, prompt)

		var recipes []map[string]any
		if strings.Contains(prompt, "MUST include at least one of these ingredients") {
			recipes = []map[string]any{
				recipePayload("Feta Omelette", []string{"eggs", "feta cheese"}),
				recipePayload("Butter Eggs", []string{"eggs", "butter"}),
			}
		} else {
			recipes = []map[string]any{
				recipePayload("Ready "+fmt.Sprint(len(prompts)), []string{"eggs"}),
			}
		}
		raw, err := json.Marshal(map[string]any{"recipes": recipes})
		if err != nil {
			t.Errorf("marshal recipes: %v", err)
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{
			"choices": []any{
				map[string]any{"message": map[string]any{"content": string(raw)}},
			},
		})
	}))
	defer server.Close()

	generator := &DeepSeekRecipeGenerator{
		apiKey:  "test-key",
		baseURL: server.URL,
		model:   "test-model",
		client:  server.Client(),
	}
	result, err := generator.Generate(context.Background(), []string{"eggs"}, nil, DefaultRecipeLimit)
	if err != nil {
		t.Fatal(err)
	}
	ready, missing := ClassifyGeneratedRecipes(result.Recipes, []string{"eggs"})
	if len(ready) != 2 || len(missing) != 2 {
		t.Fatalf("expected 2 ready and 2 missing, got %d and %d: %+v", len(ready), len(missing), result.Recipes)
	}
	if len(prompts) < 3 {
		t.Fatalf("expected a strict missing retry, got %d prompts", len(prompts))
	}
	foundStrict := false
	for _, prompt := range prompts {
		if strings.Contains(prompt, "MUST include at least one of these ingredients") {
			foundStrict = true
			if !strings.Contains(prompt, "feta cheese") {
				t.Fatalf("strict prompt did not list candidate ingredients: %s", prompt)
			}
		}
	}
	if !foundStrict {
		t.Fatal("expected at least one strict missing-section prompt")
	}
}

func TestMissingIngredientCandidatesSkipsPantryItems(t *testing.T) {
	candidates := missingIngredientCandidates([]string{"eggs", "cheddar cheese", "butter", "milk"})
	if len(candidates) == 0 {
		t.Fatal("expected fallback candidates")
	}
	pantry := []string{"eggs", "cheddar cheese", "butter", "milk"}
	available := map[string]bool{}
	for _, name := range pantry {
		available[normalizeFood(name)] = true
	}
	for _, candidate := range candidates {
		if pantryHas(available, candidate) {
			t.Fatalf("candidate %q is already covered by the pantry: %+v", candidate, candidates)
		}
	}
}

func recipePayload(title string, ingredients []string) map[string]any {
	return map[string]any{
		"title":                title,
		"description":          "A test recipe.",
		"difficulty":           "easy",
		"serving":              2,
		"estimatedTimeMinutes": 15,
		"kcal":                 250,
		"proteinGrams":         12,
		"fatGrams":             8,
		"ingredients":          ingredients,
		"steps":                []string{"Cook it."},
	}
}
