package services

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"hash/fnv"
	"io"
	"net/http"
	"strings"
	"time"

	"picnic/backend/internal/config"
	"picnic/backend/internal/foodname"
	"picnic/backend/internal/models"
)

// GeneratedRecipe is the model's recipe shape before it is persisted.
type GeneratedRecipe struct {
	Title                string   `json:"title"`
	Description          string   `json:"description"`
	Difficulty           string   `json:"difficulty"`
	Serving              int      `json:"serving"`
	EstimatedTimeMinutes int      `json:"estimatedTimeMinutes"`
	Kcal                 int      `json:"kcal"`
	ProteinGrams         int      `json:"proteinGrams"`
	FatGrams             int      `json:"fatGrams"`
	Ingredients          []string `json:"ingredients"`
	Steps                []string `json:"steps"`
}

type GenerationResult struct {
	Recipes       []GeneratedRecipe
	Sources       []models.RecipeSource
	WebSearchUsed bool
}

// RecipeGenerator creates new recipe ideas from a pantry. Implementations may
// consult the web.
type RecipeGenerator interface {
	Generate(ctx context.Context, pantry, avoidTitles []string, limit int) (*GenerationResult, error)
	// GenerateForSection creates one recipe for a single results section.
	GenerateForSection(ctx context.Context, pantry, avoidTitles []string, section RecipeSection) (*GenerationResult, error)
}

// RecipeSection identifies which results section an extra recipe belongs to.
type RecipeSection string

const (
	SectionReadyToMake RecipeSection = "ready"
	SectionNeedToBuy   RecipeSection = "missing"
)

const (
	// DefaultRecipeLimit is the number of AI recipes requested per suggestion:
	// two ready to make and two missing a few ingredients.
	DefaultRecipeLimit = 4
	maxRecipeLimit     = 5

	// maxParsedRecipes is deliberately larger than any section target. The
	// model sometimes returns more recipes than asked for, ordered by group;
	// trimming to the target before classifying could silently drop every
	// missing-ingredient recipe.
	maxParsedRecipes = 12

	// missingSectionAttempts bounds the focused "missing" retries. Each retry
	// uses the no-web JSON path, so it stays fast and makes the model commit to
	// an ingredient that is genuinely outside the pantry.
	missingSectionAttempts = 3
)

// DeepSeekRecipeGenerator uses deepseek-flash's server-side web search tool.
type DeepSeekRecipeGenerator struct {
	apiKey  string
	baseURL string
	model   string
	client  *http.Client
}

func NewDeepSeekRecipeGenerator(cfg *config.Config) *DeepSeekRecipeGenerator {
	return &DeepSeekRecipeGenerator{
		apiKey:  cfg.DeepSeekAPIKey,
		baseURL: cfg.DeepSeekBaseURL,
		model:   cfg.DeepSeekModel,
		client:  &http.Client{Timeout: 150 * time.Second},
	}
}

type recipeTool struct {
	Type string `json:"type"`
}

type generationRequest struct {
	Model          string        `json:"model"`
	Messages       []chatMessage `json:"messages"`
	Tools          []recipeTool  `json:"tools,omitempty"`
	Thinking       any           `json:"thinking,omitempty"`
	ResponseFormat any           `json:"response_format,omitempty"`
	Temperature    float64       `json:"temperature"`
	MaxTokens      int           `json:"max_tokens"`
}

type toolCall struct {
	Type    string `json:"type"`
	Kind    string `json:"kind"`
	Status  string `json:"status"`
	Sources []struct {
		Title string `json:"title"`
		URL   string `json:"url"`
	} `json:"sources"`
	Page *struct {
		Title string `json:"title"`
		URL   string `json:"url"`
	} `json:"page"`
}

type toolStep struct {
	Calls []toolCall `json:"calls"`
}

type generationResponse struct {
	Choices []struct {
		Message struct {
			Content         string     `json:"content"`
			ServerToolCalls []toolStep `json:"server_tool_calls"`
		} `json:"message"`
		FinishReason string `json:"finish_reason"`
	} `json:"choices"`
	Error *struct {
		Message string `json:"message"`
	} `json:"error,omitempty"`
}

// Generate asks the model for a balanced mix of ready-to-make recipes and
// recipes that need a few extra ingredients, so both sections of the results
// page have content. If the first pass is lopsided, it makes one extra request
// for the missing slots, then keeps retrying the missing group with a strict
// ingredient list if the model still returns only pantry-covered recipes. It
// first asks the model to research the web; if the web-enabled call fails or
// returns no usable JSON, it retries in plain JSON mode so the app still gets
// fresh recipes.
func (g *DeepSeekRecipeGenerator) Generate(ctx context.Context, pantry, avoidTitles []string, limit int) (*GenerationResult, error) {
	if g.apiKey == "" {
		return nil, errors.New("DEEPSEEK_API_KEY is not configured")
	}
	if limit <= 0 || limit > maxRecipeLimit {
		limit = DefaultRecipeLimit
	}
	readyTarget, missingTarget := splitGenerationTargets(limit)
	return g.generateTargets(ctx, pantry, avoidTitles, readyTarget, missingTarget)
}

// GenerateForSection creates one extra recipe for a single results section,
// keeping the same web-research and plain-JSON fallback behavior as Generate.
func (g *DeepSeekRecipeGenerator) GenerateForSection(ctx context.Context, pantry, avoidTitles []string, section RecipeSection) (*GenerationResult, error) {
	if g.apiKey == "" {
		return nil, errors.New("DEEPSEEK_API_KEY is not configured")
	}
	switch section {
	case SectionReadyToMake:
		return g.generateTargets(ctx, pantry, avoidTitles, 1, 0)
	case SectionNeedToBuy:
		return g.generateTargets(ctx, pantry, avoidTitles, 0, 1)
	default:
		return nil, fmt.Errorf("unknown recipe section %q", section)
	}
}

func (g *DeepSeekRecipeGenerator) generateTargets(ctx context.Context, pantry, avoidTitles []string, readyTarget, missingTarget int) (*GenerationResult, error) {
	var lastErr error
	for _, useWeb := range []bool{true, false} {
		result, err := g.generate(ctx, pantry, avoidTitles, readyTarget, missingTarget, useWeb, nil)
		if err != nil {
			lastErr = err
			continue
		}
		if len(result.Recipes) == 0 {
			lastErr = errors.New("the recipe model returned no usable recipes")
			continue
		}
		return g.fillMissingSections(ctx, result, pantry, avoidTitles, readyTarget, missingTarget, useWeb), nil
	}
	if lastErr != nil {
		return nil, lastErr
	}
	return nil, errors.New("the recipe model returned no usable recipes")
}

// fillMissingSections tops up a lopsided generation with a focused follow-up
// request, then trims the merged result back to the requested section sizes.
//
// The missing section gets special treatment: a prompt that asks for "some
// ready and some missing" recipes can still come back all-ready, especially
// with a large pantry. When that happens the generator retries with the no-web
// JSON path and a short list of ingredients that are definitely not in the
// pantry, so at least one recipe has to fall into the shopping-list group.
func (g *DeepSeekRecipeGenerator) fillMissingSections(ctx context.Context, first *GenerationResult, pantry, avoidTitles []string, readyTarget, missingTarget int, useWeb bool) *GenerationResult {
	merged := &GenerationResult{
		Recipes:       append([]GeneratedRecipe{}, first.Recipes...),
		Sources:       append([]models.RecipeSource{}, first.Sources...),
		WebSearchUsed: first.WebSearchUsed,
	}

	ready, missing := ClassifyGeneratedRecipes(merged.Recipes, pantry)
	readyShort := readyTarget - len(ready)
	missingShort := missingTarget - len(missing)
	if readyShort > 0 || missingShort > 0 {
		if readyShort < 0 {
			readyShort = 0
		}
		if missingShort < 0 {
			missingShort = 0
		}
		extra, err := g.generate(ctx, pantry, mergedAvoidTitles(avoidTitles, merged.Recipes), readyShort, missingShort, useWeb, nil)
		if err == nil {
			merged.merge(extra)
		}
	}

	// Retry only the missing group. This is the fallback that keeps the section
	// from ending up empty when the balanced request keeps returning recipes
	// that the pantry already covers.
	for attempt := 0; attempt < missingSectionAttempts; attempt++ {
		_, missing = ClassifyGeneratedRecipes(merged.Recipes, pantry)
		short := missingTarget - len(missing)
		if short <= 0 {
			break
		}
		candidates := missingIngredientCandidates(pantry)
		extra, err := g.generate(ctx, pantry, mergedAvoidTitles(avoidTitles, merged.Recipes), 0, short, false, candidates)
		if err != nil || len(extra.Recipes) == 0 {
			continue
		}
		merged.merge(extra)
	}

	merged.Recipes = selectBalancedRecipes(merged.Recipes, pantry, readyTarget, missingTarget)
	return merged
}

func mergedAvoidTitles(avoidTitles []string, recipes []GeneratedRecipe) []string {
	avoid := make([]string, 0, len(avoidTitles)+len(recipes))
	avoid = append(avoid, avoidTitles...)
	for _, recipe := range recipes {
		avoid = append(avoid, recipe.Title)
	}
	return avoid
}

func (r *GenerationResult) merge(extra *GenerationResult) {
	if extra == nil || len(extra.Recipes) == 0 {
		return
	}
	r.Recipes = append(r.Recipes, extra.Recipes...)
	r.WebSearchUsed = r.WebSearchUsed || extra.WebSearchUsed
	for _, source := range extra.Sources {
		r.addSource(source.Title, source.URL)
	}
}

func (g *DeepSeekRecipeGenerator) generate(ctx context.Context, pantry, avoidTitles []string, readyTarget, missingTarget int, useWeb bool, missingCandidates []string) (*GenerationResult, error) {
	request := generationRequest{
		Model: g.model,
		Messages: []chatMessage{
			{Role: "system", Content: recipeSystemPrompt},
			{Role: "user", Content: buildRecipePromptWithCandidates(pantry, avoidTitles, readyTarget, missingTarget, useWeb, missingCandidates)},
		},
		Thinking:    map[string]string{"type": "disabled"},
		Temperature: 0.7,
		MaxTokens:   4096,
	}
	if useWeb {
		request.Tools = []recipeTool{{Type: "deepseek_web_search"}}
	} else {
		// Chat Completions rejects response_format together with server tools,
		// so JSON mode is used only for the no-tools fallback.
		request.ResponseFormat = map[string]string{"type": "json_object"}
		request.Temperature = 0.4
	}

	body, err := json.Marshal(request)
	if err != nil {
		return nil, err
	}
	httpReq, err := http.NewRequestWithContext(ctx, http.MethodPost, g.baseURL+"/chat/completions", bytes.NewReader(body))
	if err != nil {
		return nil, err
	}
	httpReq.Header.Set("Authorization", "Bearer "+g.apiKey)
	httpReq.Header.Set("Content-Type", "application/json")

	resp, err := g.client.Do(httpReq)
	if err != nil {
		return nil, fmt.Errorf("deepseek recipe request: %w", err)
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
	if err != nil {
		return nil, err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, fmt.Errorf("deepseek returned %s: %s", resp.Status, truncate(string(raw), 400))
	}

	var parsed generationResponse
	if err := json.Unmarshal(raw, &parsed); err != nil {
		return nil, fmt.Errorf("decode recipe response: %w", err)
	}
	if parsed.Error != nil {
		return nil, fmt.Errorf("deepseek error: %s", parsed.Error.Message)
	}
	if len(parsed.Choices) == 0 {
		return nil, errors.New("deepseek returned no choices")
	}
	content := parsed.Choices[0].Message.Content
	// Parse generously and let classification/selection trim the final set.
	// Trimming here would keep only the first N recipes, which is often the
	// ready group, and would silently throw away missing-ingredient recipes.
	recipes, err := parseGeneratedRecipes(content, maxParsedRecipes, avoidTitles)
	if err != nil {
		return nil, err
	}

	result := &GenerationResult{Recipes: recipes, Sources: []models.RecipeSource{}}
	for _, step := range parsed.Choices[0].Message.ServerToolCalls {
		for _, call := range step.Calls {
			if call.Kind == "search" || call.Kind == "deep_search" || call.Kind == "image_search" || call.Kind == "deep_image_search" {
				result.WebSearchUsed = true
			}
			for _, source := range call.Sources {
				result.addSource(source.Title, source.URL)
			}
			if call.Page != nil {
				result.addSource(call.Page.Title, call.Page.URL)
			}
		}
	}
	return result, nil
}

// splitGenerationTargets divides a requested recipe count into the two result
// sections, keeping the ready-to-make group slightly larger when the count is
// odd.
func splitGenerationTargets(limit int) (int, int) {
	ready := (limit + 1) / 2
	if ready < 1 {
		ready = 1
	}
	return ready, limit - ready
}

// ClassifyGeneratedRecipes groups generated recipes by whether the pantry
// covers every ingredient, using the same rules as SuggestRecipes.
func ClassifyGeneratedRecipes(recipes []GeneratedRecipe, pantry []string) (ready, missing []GeneratedRecipe) {
	available := make(map[string]bool, len(pantry))
	for _, name := range pantry {
		available[normalizeFood(name)] = true
	}
	ready = make([]GeneratedRecipe, 0, len(recipes))
	missing = make([]GeneratedRecipe, 0, len(recipes))
	for _, recipe := range recipes {
		needsIngredients := false
		for _, ingredient := range recipe.Ingredients {
			if !pantryHas(available, ingredient) {
				needsIngredients = true
				break
			}
		}
		if needsIngredients {
			missing = append(missing, recipe)
		} else {
			ready = append(ready, recipe)
		}
	}
	return ready, missing
}

// commonMissingIngredients is the fallback vocabulary for the focused
// missing-section retry. They are generic grocery items that pair with a wide
// range of pantry staples; candidates already covered by the pantry are
// filtered out before they reach the prompt.
var commonMissingIngredients = []string{
	"cheddar cheese", "feta cheese", "parmesan cheese", "mozzarella cheese",
	"butter", "heavy cream", "milk", "yogurt", "eggs",
	"garlic", "onions", "scallions", "ginger", "lemon", "lime",
	"tomatoes", "bell pepper", "mushrooms", "spinach", "carrots",
	"zucchini", "potatoes", "chicken", "bacon", "sausage",
	"canned tuna", "shrimp", "pasta", "rice", "bread", "tortillas",
	"noodles", "couscous", "beans", "chickpeas", "corn", "peas",
	"coconut milk", "tomato paste", "soy sauce", "chili flakes",
	"paprika", "cumin", "honey", "mustard", "vinegar",
}

// missingIngredientCandidates returns a handful of common ingredients that the
// pantry definitely does not cover. The focused retry uses them as a hard
// constraint, so the model cannot quietly return another all-ready recipe.
func missingIngredientCandidates(pantry []string) []string {
	available := make(map[string]bool, len(pantry))
	for _, name := range pantry {
		available[normalizeFood(name)] = true
	}
	out := make([]string, 0, 6)
	for _, candidate := range commonMissingIngredients {
		if pantryHas(available, candidate) {
			continue
		}
		out = append(out, candidate)
		if len(out) == 6 {
			break
		}
	}
	return out
}

// selectBalancedRecipes returns at most readyTarget and missingTarget recipes,
// ready first, so the API never shows a lopsided page.
func selectBalancedRecipes(recipes []GeneratedRecipe, pantry []string, readyTarget, missingTarget int) []GeneratedRecipe {
	ready, missing := ClassifyGeneratedRecipes(recipes, pantry)
	if len(ready) > readyTarget {
		ready = ready[:readyTarget]
	}
	if len(missing) > missingTarget {
		missing = missing[:missingTarget]
	}
	out := make([]GeneratedRecipe, 0, len(ready)+len(missing))
	out = append(out, ready...)
	out = append(out, missing...)
	return out
}

func (r *GenerationResult) addSource(title, url string) {
	url = strings.TrimSpace(url)
	if url == "" || len(r.Sources) >= 8 {
		return
	}
	for _, existing := range r.Sources {
		if existing.URL == url {
			return
		}
	}
	r.Sources = append(r.Sources, models.RecipeSource{Title: strings.TrimSpace(title), URL: url})
}

const recipeSystemPrompt = "You are a practical recipe developer for a fridge-to-recipes app. " +
	"You research realistic cooking techniques and produce original, concise recipes. " +
	"You always answer with valid JSON only, never markdown or commentary."

func buildRecipePrompt(pantry, avoidTitles []string, readyTarget, missingTarget int, useWeb bool) string {
	return buildRecipePromptWithCandidates(pantry, avoidTitles, readyTarget, missingTarget, useWeb, nil)
}

func buildRecipePromptWithCandidates(pantry, avoidTitles []string, readyTarget, missingTarget int, useWeb bool, missingCandidates []string) string {
	var builder strings.Builder
	if useWeb {
		builder.WriteString("Use the deepseek_web_search tool to research current, well-reviewed recipes and techniques before writing.\n")
	} else {
		builder.WriteString("Use your culinary knowledge to create the recipes.\n")
	}
	builder.WriteString("Create " + fmt.Sprint(readyTarget+missingTarget) + " distinct recipes for a home cook using the pantry below.\n")
	builder.WriteString("Pantry (use these exact names when the ingredient is present): " + strings.Join(foodname.NormalizeAll(pantry), ", ") + "\n")
	builder.WriteString("Assume salt, pepper, water and a neutral cooking oil are always available. Do not list them as ingredients.\n")
	builder.WriteString("Split the recipes into exactly two groups:\n")
	if readyTarget > 0 {
		builder.WriteString("- " + fmt.Sprint(readyTarget) + " ready-to-make recipes that list only ingredients from the pantry and no others.\n")
	}
	if missingTarget > 0 {
		builder.WriteString("- " + fmt.Sprint(missingTarget) + " missing-a-few-ingredients recipes that each need 1 to 3 ingredients outside the pantry, with everything else from the pantry.\n")
	}
	builder.WriteString("Do not create extra recipes in either group.\n")
	if missingTarget > 0 && len(missingCandidates) > 0 {
		builder.WriteString("Every missing-a-few-ingredients recipe MUST include at least one of these ingredients, which are NOT in the pantry: " + strings.Join(missingCandidates, ", ") + ".\n")
		builder.WriteString("Do not put one of those ingredients in a ready-to-make recipe. Do not skip it: a missing recipe without one of them is invalid.\n")
	}
	builder.WriteString("List each ingredient as a generic grocery name only. Never include a brand, quantity, unit, size, packaging, condition, preparation word, or description.\n")
	builder.WriteString("Good: [\"milk\",\"oil\",\"olive oil\",\"water\",\"eggs\",\"tomatoes\",\"cheddar cheese\"].\n")
	builder.WriteString("Bad: [\"spoiled milk\",\"used oil\",\"3 spoons olive oil\",\"bottled water\",\"2 medium tomatoes, diced\",\"100 g fresh spinach\",\"4 large eggs\"].\n")
	builder.WriteString("Put amounts and preparation only in the steps, never in the ingredient name.\n")
	builder.WriteString("Recipes must be original and realistic; do not copy a source word for word.\n")
	if len(avoidTitles) > 0 {
		if len(avoidTitles) > 40 {
			avoidTitles = avoidTitles[:40]
		}
		builder.WriteString("Do not reuse these titles: " + strings.Join(avoidTitles, ", ") + ".\n")
	}
	builder.WriteString("Return JSON exactly in this shape, with no trailing text:\n")
	builder.WriteString(`{"recipes":[{"title":"...","description":"1-2 sentences","difficulty":"easy|medium|hard","serving":2,"estimatedTimeMinutes":25,"kcal":450,"proteinGrams":30,"fatGrams":18,"ingredients":["..."],"steps":["..."]}]}`)
	builder.WriteString("\nUse metric nutrition values and 3-6 concise steps per recipe.\n")
	return builder.String()
}

type generatedPayload struct {
	Recipes []GeneratedRecipe `json:"recipes"`
}

func parseGeneratedRecipes(content string, limit int, avoidTitles []string) ([]GeneratedRecipe, error) {
	start := strings.Index(content, "{")
	end := strings.LastIndex(content, "}")
	if start < 0 || end <= start {
		return nil, fmt.Errorf("recipe model did not return a JSON object: %s", truncate(content, 200))
	}
	var payload generatedPayload
	if err := json.Unmarshal([]byte(content[start:end+1]), &payload); err != nil {
		return nil, fmt.Errorf("parse generated recipes: %w", err)
	}
	avoid := make(map[string]bool, len(avoidTitles))
	for _, title := range avoidTitles {
		avoid[normalizeTitle(title)] = true
	}
	out := make([]GeneratedRecipe, 0, len(payload.Recipes))
	for i := range payload.Recipes {
		recipe := payload.Recipes[i]
		if !normalizeGeneratedRecipe(&recipe) {
			continue
		}
		key := normalizeTitle(recipe.Title)
		if avoid[key] {
			continue
		}
		avoid[key] = true
		out = append(out, recipe)
		if len(out) == limit {
			break
		}
	}
	if len(out) == 0 {
		return nil, errors.New("recipe model returned no usable recipes")
	}
	return out, nil
}

func normalizeGeneratedRecipe(recipe *GeneratedRecipe) bool {
	recipe.Title = strings.Join(strings.Fields(strings.TrimSpace(recipe.Title)), " ")
	if recipe.Title == "" || len([]rune(recipe.Title)) > 120 {
		return false
	}
	recipe.Description = strings.TrimSpace(recipe.Description)
	if recipe.Description == "" {
		recipe.Description = "A fresh recipe generated for the ingredients in your fridge."
	}
	if len([]rune(recipe.Description)) > 700 {
		recipe.Description = string([]rune(recipe.Description)[:700])
	}
	recipe.Difficulty = strings.ToLower(strings.TrimSpace(recipe.Difficulty))
	if recipe.Difficulty != "easy" && recipe.Difficulty != "medium" && recipe.Difficulty != "hard" {
		recipe.Difficulty = "easy"
	}
	recipe.Serving = clamp(recipe.Serving, 1, 20)
	recipe.EstimatedTimeMinutes = clamp(recipe.EstimatedTimeMinutes, 5, 1440)
	recipe.Kcal = clamp(recipe.Kcal, 0, 5000)
	recipe.ProteinGrams = clamp(recipe.ProteinGrams, 0, 500)
	recipe.FatGrams = clamp(recipe.FatGrams, 0, 500)
	recipe.Ingredients = cleanGeneratedIngredientNames(recipe.Ingredients, 25, 100)
	recipe.Steps = cleanGeneratedStrings(recipe.Steps, 15, 1500)
	return len(recipe.Ingredients) > 0 && len(recipe.Steps) > 0
}

func cleanGeneratedIngredientNames(values []string, maxCount, maxRunes int) []string {
	out := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		name := foodname.Normalize(value)
		if name == "" || len([]rune(name)) > maxRunes || seen[name] {
			continue
		}
		seen[name] = true
		out = append(out, name)
		if len(out) == maxCount {
			break
		}
	}
	return out
}

func cleanGeneratedStrings(values []string, maxCount, maxRunes int) []string {
	out := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		value = strings.Join(strings.Fields(strings.TrimSpace(value)), " ")
		if value == "" || len([]rune(value)) > maxRunes {
			continue
		}
		key := strings.ToLower(value)
		if seen[key] {
			continue
		}
		seen[key] = true
		out = append(out, value)
		if len(out) == maxCount {
			break
		}
	}
	return out
}

func normalizeTitle(value string) string {
	return strings.ToLower(strings.Join(strings.Fields(strings.TrimSpace(value)), " "))
}

func clamp(value, low, high int) int {
	if value < low {
		return low
	}
	if value > high {
		return high
	}
	return value
}

// GeneratedRecipeImage picks a stable stock image for an AI-generated recipe,
// which does not have its own photo. It prefers a category that matches the
// title or ingredient names over a random food shot.
func GeneratedRecipeImage(title string, ingredients []string) string {
	text := normalizeTitle(title + " " + strings.Join(ingredients, " "))
	images := map[string]string{
		"pasta":   "https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=1200&q=80",
		"soup":    "https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=1200&q=80",
		"stew":    "https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=1200&q=80",
		"rice":    "https://images.unsplash.com/photo-1603133872878-684f208fb84b?auto=format&fit=crop&w=1200&q=80",
		"egg":     "https://images.unsplash.com/photo-1510693206972-df098062cb71?auto=format&fit=crop&w=1200&q=80",
		"toast":   "https://images.unsplash.com/photo-1528735602780-2552fd46c7af?auto=format&fit=crop&w=1200&q=80",
		"bread":   "https://images.unsplash.com/photo-1528735602780-2552fd46c7af?auto=format&fit=crop&w=1200&q=80",
		"salad":   "https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=1200&q=80",
		"chicken": "https://images.unsplash.com/photo-1532550907401-a500c9a57435?auto=format&fit=crop&w=1200&q=80",
	}
	for keyword, image := range images {
		if containsFood(text, keyword) {
			return image
		}
	}
	// Stable fallback so the same generated recipe keeps the same visual.
	fallbacks := []string{
		"https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=1200&q=80",
		"https://images.unsplash.com/photo-1495521821757-a1efb6729352?auto=format&fit=crop&w=1200&q=80",
	}
	hash := fnv.New32a()
	_, _ = hash.Write([]byte(normalizeTitle(title)))
	return fallbacks[int(hash.Sum32())%len(fallbacks)]
}
