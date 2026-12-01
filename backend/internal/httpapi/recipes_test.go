package httpapi

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"

	"picnic/backend/internal/services"
)

type stubRecipeImageFinder struct {
	images map[string]string
}

func (f stubRecipeImageFinder) FindRecipeImage(_ context.Context, title string, _ []string) (string, error) {
	return f.images[title], nil
}

func TestFindRecipeImagesFallsBackWhenPhotoDoesNotLoad(t *testing.T) {
	imageServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "image/jpeg")
		w.WriteHeader(http.StatusPartialContent)
	}))
	defer imageServer.Close()

	missingServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Error(w, "expired", http.StatusNotFound)
	}))
	defer missingServer.Close()

	recipes := []services.GeneratedRecipe{
		{Title: "Lemon Spinach Pasta", Ingredients: []string{"pasta", "spinach"}},
		{Title: "Broken Bowl", Ingredients: []string{"rice"}},
	}
	server := &Server{
		imageFinder: stubRecipeImageFinder{images: map[string]string{
			"Lemon Spinach Pasta": imageServer.URL + "/pasta.jpg",
			"Broken Bowl":         missingServer.URL + "/missing.jpg",
		}},
		imageClient: imageServer.Client(),
	}

	images := server.findRecipeImages(context.Background(), recipes)
	if images[0] != imageServer.URL+"/pasta.jpg" {
		t.Fatalf("expected the loadable image, got %q", images[0])
	}
	wantFallback := services.GeneratedRecipeImage("Broken Bowl", []string{"rice"})
	if images[1] != wantFallback {
		t.Fatalf("expected fallback %q, got %q", wantFallback, images[1])
	}
}
