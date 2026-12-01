package services

import (
	"sort"
	"strings"
	"unicode"

	"picnic/backend/internal/models"
)

// SuggestRecipes splits recipes into ready-to-make and missing-a-few based on
// case-insensitive pantry membership.
func SuggestRecipes(recipes []models.Recipe, pantry []string) ([]models.SuggestedRecipe, []models.SuggestedRecipe) {
	available := make(map[string]bool, len(pantry))
	for _, name := range pantry {
		available[normalizeFood(name)] = true
	}

	ready := make([]models.SuggestedRecipe, 0)
	need := make([]models.SuggestedRecipe, 0)
	for _, recipe := range recipes {
		used := make([]string, 0, len(recipe.Ingredients))
		missing := make([]string, 0, len(recipe.Ingredients))
		for _, ingredient := range recipe.Ingredients {
			if pantryHas(available, ingredient.Name) {
				used = append(used, ingredient.Name)
			} else {
				missing = append(missing, ingredient.Name)
			}
		}
		suggested := models.SuggestedRecipe{
			Recipe:             recipe,
			IngredientsUsed:    used,
			IngredientsMissing: missing,
		}
		if len(missing) == 0 {
			ready = append(ready, suggested)
		} else {
			need = append(need, suggested)
		}
	}

	sort.SliceStable(ready, func(i, j int) bool {
		return strings.ToLower(ready[i].Title) < strings.ToLower(ready[j].Title)
	})
	sort.SliceStable(need, func(i, j int) bool {
		if len(need[i].IngredientsMissing) != len(need[j].IngredientsMissing) {
			return len(need[i].IngredientsMissing) < len(need[j].IngredientsMissing)
		}
		return strings.ToLower(need[i].Title) < strings.ToLower(need[j].Title)
	})
	return ready, need
}

func pantryHas(available map[string]bool, ingredient string) bool {
	normalized := normalizeFood(ingredient)
	if available[normalized] {
		return true
	}
	// Salt, pepper, water and cooking oil are treated as kitchen staples and
	// do not force a recipe into the shopping list.
	if isStaple(normalized) {
		return true
	}
	// Tolerate the common singular/plural mismatch without a stemming library.
	if strings.HasSuffix(normalized, "es") && available[strings.TrimSuffix(normalized, "es")] {
		return true
	}
	if strings.HasSuffix(normalized, "s") && available[strings.TrimSuffix(normalized, "s")] {
		return true
	}
	if available[normalized+"s"] || available[normalized+"es"] {
		return true
	}
	// AI recipes often keep quantities ("4 large eggs", "100 g spinach").
	// Accept a pantry name when it appears as a whole word in the ingredient.
	for candidate := range available {
		if containsFood(normalized, candidate) {
			return true
		}
		if containsFood(normalized, candidate+"s") || containsFood(normalized, candidate+"es") {
			return true
		}
		singular := strings.TrimSuffix(candidate, "s")
		if singular != candidate && containsFood(normalized, singular) {
			return true
		}
	}
	return false
}

func isStaple(normalized string) bool {
	switch normalized {
	case "salt", "pepper", "black pepper", "sea salt", "kosher salt",
		"water", "oil", "olive oil", "vegetable oil", "cooking oil",
		"salt and pepper", "salt & pepper":
		return true
	}
	if containsFood(normalized, "salt") && !containsFood(normalized, "salted") {
		return true
	}
	if strings.Contains(normalized, "black pepper") || strings.Contains(normalized, "to taste") {
		return true
	}
	if containsFood(normalized, "water") || containsFood(normalized, "oil") {
		return true
	}
	return false
}

// containsFood reports whether needle appears as a whole word or phrase inside
// haystack, so "milk" does not match "buttermilk".
func containsFood(haystack, needle string) bool {
	if needle == "" || len(needle) > len(haystack) {
		return false
	}
	offset := 0
	for {
		index := strings.Index(haystack[offset:], needle)
		if index < 0 {
			return false
		}
		start := offset + index
		end := start + len(needle)
		beforeOK := start == 0 || !isWordRune(rune(haystack[start-1]))
		afterOK := end == len(haystack) || !isWordRune(rune(haystack[end]))
		if beforeOK && afterOK {
			return true
		}
		offset = start + 1
	}
}

func isWordRune(value rune) bool {
	return unicode.IsLetter(value) || unicode.IsDigit(value)
}

func normalizeFood(value string) string {
	return strings.Join(strings.Fields(strings.ToLower(strings.TrimSpace(value))), " ")
}
