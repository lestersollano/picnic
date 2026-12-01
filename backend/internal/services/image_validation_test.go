package services

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestValidateRecipeImageURLAcceptsLoadableImage(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if got := r.Header.Get("Range"); got != "bytes=0-0" {
			t.Errorf("expected a ranged request, got %q", got)
		}
		w.Header().Set("Content-Type", "image/jpeg")
		w.WriteHeader(http.StatusPartialContent)
	}))
	defer server.Close()

	if err := ValidateRecipeImageURL(context.Background(), server.Client(), server.URL+"/dish.jpg"); err != nil {
		t.Fatalf("expected a valid image, got %v", err)
	}
}

func TestValidateRecipeImageURLRejectsUnusableResults(t *testing.T) {
	okServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		w.WriteHeader(http.StatusOK)
	}))
	defer okServer.Close()

	htmlServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.WriteHeader(http.StatusOK)
	}))
	defer htmlServer.Close()

	missingServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Error(w, "gone", http.StatusNotFound)
	}))
	defer missingServer.Close()

	cases := []struct {
		name string
		url  string
	}{
		{name: "not a url", url: "not-a-url"},
		{name: "html page", url: htmlServer.URL + "/page"},
		{name: "missing image", url: missingServer.URL + "/gone.jpg"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if err := ValidateRecipeImageURL(context.Background(), okServer.Client(), tc.url); err == nil {
				t.Fatalf("expected %q to be rejected", tc.url)
			}
		})
	}
}
