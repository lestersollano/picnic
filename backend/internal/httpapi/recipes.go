package httpapi

import (
	"context"
	"errors"
	"log"
	"net/http"
	"strings"
	"sync"

	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/auth"
	"picnic/backend/internal/foodname"
	"picnic/backend/internal/models"
	"picnic/backend/internal/services"
	"picnic/backend/internal/store"
)

func (s *Server) listRecipes(c *gin.Context) {
	limit, offset := pageParams(c)
	recipes, err := s.store.ListRecipes(c.Request.Context(), c.Query("q"), limit, offset, s.viewerID(c))
	if err != nil {
		fail(c, http.StatusInternalServerError, "recipes_failed", "Could not load recipes.")
		return
	}
	for i := range recipes {
		recipes[i].ImageURL = s.resolveImage(c, recipes[i].ImageURL)
	}
	c.JSON(http.StatusOK, gin.H{"recipes": recipes, "limit": limit, "offset": offset})
}

func (s *Server) getRecipe(c *gin.Context) {
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	recipe, err := s.store.GetRecipe(c.Request.Context(), id, s.viewerID(c))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "recipe_not_found", "That recipe does not exist.")
			return
		}
		fail(c, http.StatusInternalServerError, "recipe_failed", "Could not load that recipe.")
		return
	}
	recipe.ImageURL = s.resolveImage(c, recipe.ImageURL)
	c.JSON(http.StatusOK, gin.H{"recipe": recipe})
}

func (s *Server) deleteRecipe(c *gin.Context) {
	user, _ := currentUser(c)
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	recipe, err := s.store.GetRecipe(c.Request.Context(), id, user.ID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "recipe_not_found", "That recipe no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "recipe_failed", "Could not load that recipe.")
		return
	}
	if recipe.OwnerID != user.ID {
		fail(c, http.StatusForbidden, "forbidden", "You can only delete your own recipes.")
		return
	}
	if err := s.store.DeleteRecipe(c.Request.Context(), id, user.ID); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "recipe_not_found", "That recipe no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "delete_failed", "Could not delete that recipe.")
		return
	}
	c.Status(http.StatusNoContent)
}

type createRecipeRequest struct {
	Title                string   `json:"title"`
	ImageURL             string   `json:"imageUrl"`
	Kcal                 int      `json:"kcal"`
	ProteinGrams         int      `json:"proteinGrams"`
	FatGrams             int      `json:"fatGrams"`
	Description          string   `json:"description"`
	Difficulty           string   `json:"difficulty"`
	Serving              int      `json:"serving"`
	EstimatedTimeMinutes int      `json:"estimatedTimeMinutes"`
	Ingredients          []string `json:"ingredients"`
	Steps                []string `json:"steps"`
}

func (s *Server) createRecipe(c *gin.Context) {
	user, _ := currentUser(c)
	var request createRecipeRequest
	if !bindJSON(c, &request) {
		return
	}
	request.Title = strings.TrimSpace(request.Title)
	request.ImageURL = strings.TrimSpace(request.ImageURL)
	request.Description = strings.TrimSpace(request.Description)
	request.Difficulty = strings.ToLower(strings.TrimSpace(request.Difficulty))

	problems := make([]string, 0)
	if request.Title == "" || len([]rune(request.Title)) > 160 {
		problems = append(problems, "title must be 1-160 characters")
	}
	if request.ImageURL == "" || (!strings.HasPrefix(request.ImageURL, "http://") && !strings.HasPrefix(request.ImageURL, "https://") && !strings.HasPrefix(request.ImageURL, "s3://")) {
		problems = append(problems, "imageUrl must be an uploaded image or HTTP(S) URL")
	}
	if request.Description == "" || len([]rune(request.Description)) > 4000 {
		problems = append(problems, "description must be 1-4000 characters")
	}
	if request.Kcal < 0 || request.ProteinGrams < 0 || request.FatGrams < 0 {
		problems = append(problems, "nutrition values cannot be negative")
	}
	if request.Serving < 1 || request.Serving > 100 {
		problems = append(problems, "serving must be 1-100")
	}
	if request.EstimatedTimeMinutes < 1 || request.EstimatedTimeMinutes > 1440 {
		problems = append(problems, "estimatedTimeMinutes must be 1-1440")
	}
	if request.Difficulty != "easy" && request.Difficulty != "medium" && request.Difficulty != "hard" {
		problems = append(problems, "difficulty must be easy, medium or hard")
	}
	ingredients := cleanItemNames(request.Ingredients, 50, 120)
	if len(ingredients) == 0 {
		problems = append(problems, "at least one ingredient is required")
	}
	steps := cleanStrings(request.Steps, 50, 2000)
	if len(steps) == 0 {
		problems = append(problems, "at least one step is required")
	}
	if len(problems) > 0 {
		fail(c, http.StatusUnprocessableEntity, "invalid_recipe", strings.Join(problems, "; "))
		return
	}

	recipe, err := s.store.CreateRecipe(c.Request.Context(), user.ID, store.RecipeInput{
		Title: request.Title, ImageURL: request.ImageURL, Description: request.Description,
		Difficulty: request.Difficulty, Kcal: request.Kcal, ProteinGrams: request.ProteinGrams,
		FatGrams: request.FatGrams, Serving: request.Serving,
		EstimatedTimeMinutes: request.EstimatedTimeMinutes,
		Ingredients:          ingredients, Steps: steps,
	})
	if err != nil {
		fail(c, http.StatusInternalServerError, "recipe_failed", "Could not create that recipe.")
		return
	}
	recipe.ImageURL = s.resolveImage(c, recipe.ImageURL)
	c.JSON(http.StatusCreated, gin.H{"recipe": recipe})
}

type suggestRequest struct {
	Items      []string `json:"items"`
	SavePantry *bool    `json:"savePantry"`
}

// generatedRecipesPerSection keeps the AI results page balanced: two recipes
// ready to make and two that are missing a few ingredients.
const generatedRecipesPerSection = 2

func (s *Server) suggestRecipes(c *gin.Context) {
	user, _ := currentUser(c)
	var request suggestRequest
	if !bindJSON(c, &request) {
		return
	}
	items := cleanItemNames(request.Items, 100, 120)
	if len(items) == 0 {
		fail(c, http.StatusUnprocessableEntity, "missing_items", "Add at least one ingredient before finding recipes.")
		return
	}

	existing, err := s.store.ListRecipes(c.Request.Context(), "", 500, 0, user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "recipes_failed", "Could not load recipes.")
		return
	}
	for i := range existing {
		existing[i].ImageURL = s.resolveImage(c, existing[i].ImageURL)
	}

	savePantry := request.SavePantry == nil || *request.SavePantry
	pantry := make([]models.PantryItem, 0, len(items))
	if savePantry {
		saved, err := s.store.ReplacePantry(c.Request.Context(), user.ID, items)
		if err != nil {
			fail(c, http.StatusInternalServerError, "pantry_failed", "Could not save your fridge items.")
			return
		}
		pantry = saved
		// Running the AI recipe step is what makes the scan current on the
		// pantry page. A scan that is abandoned before this point leaves the
		// existing images untouched.
		if err := s.store.PromoteLatestFridgeScan(c.Request.Context(), user.ID); err != nil {
			log.Printf("could not promote the latest fridge scan: %v", err)
		}
	} else {
		for _, name := range items {
			pantry = append(pantry, models.PantryItem{Name: name})
		}
	}

	generatedReady := make([]models.SuggestedRecipe, 0)
	generatedNeed := make([]models.SuggestedRecipe, 0)
	sources := make([]models.RecipeSource, 0)
	aiGenerated := false
	webSearchUsed := false
	warning := ""
	if s.generator == nil {
		warning = "Picnic AI is not configured, so here are recipes that already exist."
	} else {
		avoidTitles := make([]string, 0, len(existing))
		for _, recipe := range existing {
			avoidTitles = append(avoidTitles, recipe.Title)
		}
		generation, genErr := s.generator.Generate(c.Request.Context(), items, avoidTitles, services.DefaultRecipeLimit)
		if genErr != nil {
			log.Printf("AI recipe generation failed: %v", genErr)
			warning = "Picnic AI could not create new recipes right now. Here are recipes that already exist."
		} else {
			webSearchUsed = generation.WebSearchUsed
			sources = generation.Sources
			imageURLs := s.findRecipeImages(c.Request.Context(), generation.Recipes)
			for i, generated := range generation.Recipes {
				saved, createErr := s.store.CreateRecipe(c.Request.Context(), user.ID, store.RecipeInput{
					Title:                generated.Title,
					ImageURL:             imageURLs[i],
					Description:          generated.Description,
					Difficulty:           generated.Difficulty,
					Kcal:                 generated.Kcal,
					ProteinGrams:         generated.ProteinGrams,
					FatGrams:             generated.FatGrams,
					Serving:              generated.Serving,
					EstimatedTimeMinutes: generated.EstimatedTimeMinutes,
					Ingredients:          generated.Ingredients,
					Steps:                generated.Steps,
				})
				if createErr != nil {
					log.Printf("could not save AI recipe %q: %v", generated.Title, createErr)
					continue
				}
				ready, need := services.SuggestRecipes([]models.Recipe{*saved}, items)
				switch {
				case len(ready) > 0 && len(generatedReady) < generatedRecipesPerSection:
					ready[0].ImageURL = s.resolveImage(c, ready[0].ImageURL)
					generatedReady = append(generatedReady, ready[0])
					aiGenerated = true
				case len(need) > 0 && len(generatedNeed) < generatedRecipesPerSection:
					need[0].ImageURL = s.resolveImage(c, need[0].ImageURL)
					generatedNeed = append(generatedNeed, need[0])
					aiGenerated = true
				}
			}
			if !aiGenerated {
				warning = "Picnic AI did not return any new recipes. Here are recipes that already exist."
			}
		}
	}

	// Last-resort fallback: never leave a section blank when the library has a
	// recipe that fits it. The AI pass still owns the page when it succeeds;
	// this only fills a section that the model could not cover.
	existingReady, existingNeed := services.SuggestRecipes(existing, items)
	if len(generatedReady) == 0 {
		generatedReady = limitSuggested(existingReady, generatedRecipesPerSection)
	}
	if len(generatedNeed) == 0 {
		generatedNeed = limitSuggested(existingNeed, generatedRecipesPerSection)
	}

	c.JSON(http.StatusOK, gin.H{
		"readyToMake":          generatedReady,
		"needToBuy":            generatedNeed,
		"generatedReadyToMake": generatedReady,
		"generatedNeedToBuy":   generatedNeed,
		"existingRecipes":      existing,
		"sources":              sources,
		"aiGenerated":          aiGenerated,
		"webSearchUsed":        webSearchUsed,
		"warning":              warning,
		"pantry":               pantry,
	})
}

func limitSuggested(recipes []models.SuggestedRecipe, limit int) []models.SuggestedRecipe {
	if len(recipes) <= limit {
		return recipes
	}
	return recipes[:limit]
}

type suggestMoreRequest struct {
	Items   []string `json:"items"`
	Section string   `json:"section"`
}

// suggestMoreRecipes generates one extra recipe for the section the user
// overscrolled. The response uses the same readyToMake/needToBuy shape as the
// main suggestion endpoint so the app can merge it without special cases.
func (s *Server) suggestMoreRecipes(c *gin.Context) {
	user, _ := currentUser(c)
	var request suggestMoreRequest
	if !bindJSON(c, &request) {
		return
	}
	section := services.RecipeSection(strings.ToLower(strings.TrimSpace(request.Section)))
	if section != services.SectionReadyToMake && section != services.SectionNeedToBuy {
		fail(c, http.StatusUnprocessableEntity, "invalid_section", "section must be ready or missing.")
		return
	}
	items := cleanItemNames(request.Items, 100, 120)
	if len(items) == 0 {
		fail(c, http.StatusUnprocessableEntity, "missing_items", "Add at least one ingredient before finding recipes.")
		return
	}
	if s.generator == nil {
		fail(c, http.StatusServiceUnavailable, "ai_not_configured", "Picnic AI is not configured.")
		return
	}

	existing, err := s.store.ListRecipes(c.Request.Context(), "", 500, 0, user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "recipes_failed", "Could not load recipes.")
		return
	}
	avoidTitles := make([]string, 0, len(existing))
	for _, recipe := range existing {
		avoidTitles = append(avoidTitles, recipe.Title)
	}

	generation, err := s.generator.GenerateForSection(c.Request.Context(), items, avoidTitles, section)
	if err != nil {
		// Fall through to the library fallback below instead of failing the
		// swipe outright.
		log.Printf("AI extra recipe generation failed: %v", err)
	}

	readyOut := make([]models.SuggestedRecipe, 0, 1)
	needOut := make([]models.SuggestedRecipe, 0, 1)
	aiGenerated := false
	if generation != nil && len(generation.Recipes) > 0 {
		imageURLs := s.findRecipeImages(c.Request.Context(), generation.Recipes)
		for i, generated := range generation.Recipes {
			saved, createErr := s.store.CreateRecipe(c.Request.Context(), user.ID, store.RecipeInput{
				Title:                generated.Title,
				ImageURL:             imageURLs[i],
				Description:          generated.Description,
				Difficulty:           generated.Difficulty,
				Kcal:                 generated.Kcal,
				ProteinGrams:         generated.ProteinGrams,
				FatGrams:             generated.FatGrams,
				Serving:              generated.Serving,
				EstimatedTimeMinutes: generated.EstimatedTimeMinutes,
				Ingredients:          generated.Ingredients,
				Steps:                generated.Steps,
			})
			if createErr != nil {
				log.Printf("could not save AI recipe %q: %v", generated.Title, createErr)
				continue
			}
			ready, need := services.SuggestRecipes([]models.Recipe{*saved}, items)
			switch {
			case len(ready) > 0:
				ready[0].ImageURL = s.resolveImage(c, ready[0].ImageURL)
				readyOut = append(readyOut, ready[0])
			case len(need) > 0:
				need[0].ImageURL = s.resolveImage(c, need[0].ImageURL)
				needOut = append(needOut, need[0])
			}
		}
		aiGenerated = len(readyOut) > 0 || len(needOut) > 0
	}

	// If the model wrote a recipe for the wrong group, or could not be reached,
	// reuse a library recipe from the requested group. The card still gets a
	// real recipe instead of surfacing an error.
	if len(readyOut) == 0 && len(needOut) == 0 {
		existingReady, existingNeed := services.SuggestRecipes(existing, items)
		switch section {
		case services.SectionReadyToMake:
			if len(existingReady) > 0 {
				existingReady[0].ImageURL = s.resolveImage(c, existingReady[0].ImageURL)
				readyOut = append(readyOut, existingReady[0])
			}
		case services.SectionNeedToBuy:
			if len(existingNeed) > 0 {
				existingNeed[0].ImageURL = s.resolveImage(c, existingNeed[0].ImageURL)
				needOut = append(needOut, existingNeed[0])
			}
		}
	}
	if len(readyOut) == 0 && len(needOut) == 0 {
		fail(c, http.StatusBadGateway, "recipe_failed", "Picnic AI could not write another recipe right now.")
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"readyToMake": readyOut,
		"needToBuy":   needOut,
		"aiGenerated": aiGenerated,
	})
}

// findRecipeImages looks up a Serper image for every generated recipe in
// parallel and falls back to a stable stock photo when the search is
// unavailable, returns nothing usable, or the returned URL cannot be loaded.
func (s *Server) findRecipeImages(ctx context.Context, recipes []services.GeneratedRecipe) []string {
	out := make([]string, len(recipes))
	var wg sync.WaitGroup
	for i := range recipes {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			recipe := recipes[i]
			if s.imageFinder != nil {
				imageURL, err := s.imageFinder.FindRecipeImage(ctx, recipe.Title, recipe.Ingredients)
				if err != nil {
					log.Printf("Serper image search failed for %q: %v", recipe.Title, err)
				} else if imageURL != "" {
					if probeErr := services.ValidateRecipeImageURL(ctx, s.imageClient, imageURL); probeErr == nil {
						out[i] = imageURL
						return
					} else {
						log.Printf("Serper image for %q failed to load (%v); using a stock photo", recipe.Title, probeErr)
					}
				}
			}
			out[i] = services.GeneratedRecipeImage(recipe.Title, recipe.Ingredients)
		}(i)
	}
	wg.Wait()
	return out
}

func (s *Server) getPantry(c *gin.Context) {
	user, _ := currentUser(c)
	items, err := s.store.ListPantry(c.Request.Context(), user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "pantry_failed", "Could not load your fridge items.")
		return
	}
	c.JSON(http.StatusOK, gin.H{"items": items})
}

type pantryRequest struct {
	Items []string `json:"items"`
}

func (s *Server) replacePantry(c *gin.Context) {
	user, _ := currentUser(c)
	var request pantryRequest
	if !bindJSON(c, &request) {
		return
	}
	items := cleanItemNames(request.Items, 100, 120)
	saved, err := s.store.ReplacePantry(c.Request.Context(), user.ID, items)
	if err != nil {
		fail(c, http.StatusInternalServerError, "pantry_failed", "Could not save your fridge items.")
		return
	}
	c.JSON(http.StatusOK, gin.H{"items": saved})
}

// cleanItemNames applies the same generic-name rules as the AI parsers to
// pantry and recipe payloads, so a quantity or description cannot enter the
// shared item catalog through the API either.
func cleanItemNames(values []string, maxCount, maxRunes int) []string {
	normalized := make([]string, 0, len(values))
	for _, value := range values {
		normalized = append(normalized, foodname.Normalize(value))
	}
	return cleanStrings(normalized, maxCount, maxRunes)
}

func cleanStrings(values []string, maxCount, maxRunes int) []string {
	out := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		value = strings.Join(strings.Fields(strings.TrimSpace(value)), " ")
		if value == "" || len([]rune(value)) > maxRunes {
			continue
		}
		key := auth.NormalizeItemName(value)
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
