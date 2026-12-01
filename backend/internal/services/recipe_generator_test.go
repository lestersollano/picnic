package services

import (
	"strings"
	"testing"
)

func TestParseGeneratedRecipesFiltersAndNormalizes(t *testing.T) {
	content := "```json\n" + `{"recipes":[` + `
		{"title":"  Lemon  Spinach Pasta ","description":"","difficulty":"EASY","serving":2,"estimatedTimeMinutes":20,"kcal":430,"proteinGrams":18,"fatGrams":12,"ingredients":["4 large eggs","100 g fresh spinach","pasta"],"steps":["Boil the pasta.","Toss everything together."]},
		{"title":"Lemon Spinach Pasta","description":"duplicate","difficulty":"easy","serving":2,"estimatedTimeMinutes":20,"kcal":1,"proteinGrams":1,"fatGrams":1,"ingredients":["eggs"],"steps":["Cook."]},
		{"title":"Existing Dish","description":"avoided","difficulty":"easy","serving":2,"estimatedTimeMinutes":20,"kcal":1,"proteinGrams":1,"fatGrams":1,"ingredients":["eggs"],"steps":["Cook."]},
		{"title":"","description":"missing title","difficulty":"easy","serving":2,"estimatedTimeMinutes":20,"kcal":1,"proteinGrams":1,"fatGrams":1,"ingredients":["eggs"],"steps":["Cook."]}
	]}` + "```"
	recipes, err := parseGeneratedRecipes(content, 3, []string{"Existing Dish"})
	if err != nil {
		t.Fatal(err)
	}
	if len(recipes) != 1 {
		t.Fatalf("expected 1 recipe, got %d: %+v", len(recipes), recipes)
	}
	got := recipes[0]
	if got.Title != "Lemon Spinach Pasta" {
		t.Fatalf("unexpected title %q", got.Title)
	}
	if got.Difficulty != "easy" {
		t.Fatalf("unexpected difficulty %q", got.Difficulty)
	}
	if got.Description == "" {
		t.Fatal("expected a fallback description")
	}
	wantIngredients := []string{"eggs", "spinach", "pasta"}
	if len(got.Ingredients) != len(wantIngredients) {
		t.Fatalf("unexpected ingredients: %+v", got.Ingredients)
	}
	for i, want := range wantIngredients {
		if got.Ingredients[i] != want {
			t.Fatalf("ingredient %d = %q, want %q", i, got.Ingredients[i], want)
		}
	}
}

func TestParseGeneratedRecipesRejectsProse(t *testing.T) {
	if _, err := parseGeneratedRecipes("Here are some recipes!", 3, nil); err == nil {
		t.Fatal("expected prose to be rejected")
	}
}

func TestSplitGenerationTargetsBalancesSections(t *testing.T) {
	cases := []struct {
		limit          int
		ready, missing int
	}{
		{limit: 4, ready: 2, missing: 2},
		{limit: 3, ready: 2, missing: 1},
		{limit: 5, ready: 3, missing: 2},
		{limit: 1, ready: 1, missing: 0},
	}
	for _, tc := range cases {
		ready, missing := splitGenerationTargets(tc.limit)
		if ready != tc.ready || missing != tc.missing {
			t.Fatalf("splitGenerationTargets(%d) = %d, %d; want %d, %d", tc.limit, ready, missing, tc.ready, tc.missing)
		}
	}
}

func TestClassifyGeneratedRecipesSplitsReadyAndMissing(t *testing.T) {
	recipes := []GeneratedRecipe{
		{Title: "Spinach Omelette", Ingredients: []string{"eggs", "spinach", "salt"}},
		{Title: "Feta Bake", Ingredients: []string{"eggs", "feta cheese"}},
	}
	ready, missing := ClassifyGeneratedRecipes(recipes, []string{"eggs", "spinach"})
	if len(ready) != 1 || ready[0].Title != "Spinach Omelette" {
		t.Fatalf("unexpected ready recipes: %+v", ready)
	}
	if len(missing) != 1 || missing[0].Title != "Feta Bake" {
		t.Fatalf("unexpected missing recipes: %+v", missing)
	}
	balanced := selectBalancedRecipes(recipes, []string{"eggs", "spinach"}, 1, 1)
	if len(balanced) != 2 || balanced[0].Title != "Spinach Omelette" || balanced[1].Title != "Feta Bake" {
		t.Fatalf("unexpected balanced selection: %+v", balanced)
	}
}

func TestBuildRecipePromptRequestsTwoOfEachSection(t *testing.T) {
	prompt := buildRecipePrompt([]string{"eggs", "spinach"}, nil, 2, 2, false)
	for _, want := range []string{
		"Create 4 distinct recipes",
		"2 ready-to-make recipes",
		"2 missing-a-few-ingredients recipes",
		"Do not create extra recipes in either group.",
	} {
		if !strings.Contains(prompt, want) {
			t.Fatalf("prompt missing %q:\n%s", want, prompt)
		}
	}
	if strings.Contains(prompt, "ideally none") {
		t.Fatalf("prompt still tells the model to prefer only ready recipes:\n%s", prompt)
	}
}

func TestGeneratedRecipeImageIsStable(t *testing.T) {
	first := GeneratedRecipeImage("Lemon Spinach Pasta", []string{"pasta", "spinach"})
	second := GeneratedRecipeImage("Lemon Spinach Pasta", []string{"pasta", "spinach"})
	if first == "" || first != second {
		t.Fatalf("expected stable image URL, got %q and %q", first, second)
	}
	if !strings.Contains(first, "1621996346565") {
		t.Fatalf("expected the pasta image, got %q", first)
	}
}
