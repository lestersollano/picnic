package services

import (
	"testing"

	"github.com/google/uuid"

	"picnic/backend/internal/models"
)

func recipe(title string, ingredients ...string) models.Recipe {
	items := make([]models.Ingredient, 0, len(ingredients))
	for _, name := range ingredients {
		items = append(items, models.Ingredient{ID: uuid.New(), Name: name})
	}
	return models.Recipe{ID: uuid.New(), Title: title, Ingredients: items}
}

func TestSuggestRecipesSplitsReadyAndMissing(t *testing.T) {
	recipes := []models.Recipe{
		recipe("Omelette", "eggs", "spinach", "cheddar cheese", "butter"),
		recipe("Pasta", "pasta", "butter", "garlic"),
		recipe("Shakshuka", "eggs", "tomatoes", "feta cheese"),
	}
	ready, need := SuggestRecipes(recipes, []string{"eggs", "spinach", "cheddar cheese", "butter", "pasta", "garlic"})
	if len(ready) != 2 {
		t.Fatalf("expected 2 ready recipes, got %d", len(ready))
	}
	if ready[0].Title != "Omelette" || ready[1].Title != "Pasta" {
		t.Fatalf("unexpected ready order: %v %v", ready[0].Title, ready[1].Title)
	}
	if len(need) != 1 || need[0].Title != "Shakshuka" {
		t.Fatalf("unexpected missing recipes: %+v", need)
	}
	if len(need[0].IngredientsMissing) != 2 {
		t.Fatalf("expected two missing ingredients, got %v", need[0].IngredientsMissing)
	}
	if len(ready[0].IngredientsUsed) != 4 {
		t.Fatalf("expected used ingredients, got %v", ready[0].IngredientsUsed)
	}
}

func TestSuggestRecipesToleratesPlurals(t *testing.T) {
	recipes := []models.Recipe{recipe("Soup", "tomatoes", "onions")}
	ready, need := SuggestRecipes(recipes, []string{"tomato", "onion"})
	if len(ready) != 1 || len(need) != 0 {
		t.Fatalf("expected plural match, ready=%d need=%d", len(ready), len(need))
	}
}

func TestSuggestRecipesMatchesQuantifiedIngredientsAndStaples(t *testing.T) {
	recipes := []models.Recipe{
		recipe("AI Pasta", "4 large eggs", "100 g fresh spinach", "120 g short pasta", "Salt and pepper to taste"),
	}
	ready, need := SuggestRecipes(recipes, []string{"eggs", "spinach", "pasta"})
	if len(ready) != 1 || len(need) != 0 {
		t.Fatalf("expected quantified ingredients to match, ready=%d need=%d missing=%v", len(ready), len(need), need)
	}
}

func TestSuggestRecipesDoesNotMatchSubstringsInsideWords(t *testing.T) {
	recipes := []models.Recipe{recipe("Bread", "buttermilk")}
	ready, need := SuggestRecipes(recipes, []string{"milk"})
	if len(ready) != 0 || len(need) != 1 {
		t.Fatalf("buttermilk must not match milk")
	}
}

func TestSuggestRecipesSortsByMissingCount(t *testing.T) {
	recipes := []models.Recipe{
		recipe("Needs three", "a", "b", "c"),
		recipe("Needs one", "a"),
	}
	_, need := SuggestRecipes(recipes, []string{})
	if len(need) != 2 {
		t.Fatalf("expected two suggestions, got %d", len(need))
	}
	if need[0].Title != "Needs one" {
		t.Fatalf("expected fewer missing items first, got %s", need[0].Title)
	}
}
