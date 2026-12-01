package services

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"picnic/backend/internal/config"
)

func TestSerperFindRecipeImageUsesBestResult(t *testing.T) {
	var gotKey, gotQuery, gotCountry, gotLanguage string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/images" {
			t.Fatalf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		gotKey = r.Header.Get("X-API-KEY")
		var payload struct {
			Query    string `json:"q"`
			Country  string `json:"gl"`
			Language string `json:"hl"`
		}
		if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
			t.Fatal(err)
		}
		gotQuery, gotCountry, gotLanguage = payload.Query, payload.Country, payload.Language
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"images":[
			{"position":1,"title":"small","imageUrl":"https://cdn.example.com/small.jpg","imageWidth":300,"imageHeight":200},
			{"position":2,"title":"Lemon Spinach Pasta","imageUrl":"https://cdn.example.com/large.jpg","imageWidth":1200,"imageHeight":900,"thumbnailUrl":"https://cdn.example.com/thumb.jpg"},
			{"position":3,"title":"wrong scheme","imageUrl":"javascript:alert(1)","imageWidth":1600,"imageHeight":1200}
		]}`))
	}))
	defer server.Close()

	finder := NewSerperImageFinder(&config.Config{
		SerperAPIKey:   "test-key",
		SerperBaseURL:  server.URL,
		SerperCountry:  "us",
		SerperLanguage: "en",
	})
	image, err := finder.FindRecipeImage(context.Background(), "Lemon Spinach Pasta", []string{"pasta", "spinach"})
	if err != nil {
		t.Fatal(err)
	}
	if image != "https://cdn.example.com/large.jpg" {
		t.Fatalf("expected the large image, got %q", image)
	}
	if gotKey != "test-key" {
		t.Fatalf("unexpected API key %q", gotKey)
	}
	if gotQuery != "Lemon Spinach Pasta recipe" || gotCountry != "us" || gotLanguage != "en" {
		t.Fatalf("unexpected payload q=%q gl=%q hl=%q", gotQuery, gotCountry, gotLanguage)
	}
}

func TestSerperFindRecipeImageRejectsEmptyResults(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(`{"images":[]}`))
	}))
	defer server.Close()

	finder := NewSerperImageFinder(&config.Config{
		SerperAPIKey:  "test-key",
		SerperBaseURL: server.URL,
	})
	if _, err := finder.FindRecipeImage(context.Background(), "Pasta", nil); err == nil {
		t.Fatal("expected an error when no images are returned")
	}
}

func TestPickSerperImageFallsBackToThumbnail(t *testing.T) {
	image, err := pickSerperImage([]serperImage{{
		Position:     1,
		ImageURL:     "not-a-url",
		ThumbnailURL: "https://cdn.example.com/thumb.jpg",
	}})
	if err != nil {
		t.Fatal(err)
	}
	if image != "https://cdn.example.com/thumb.jpg" {
		t.Fatalf("unexpected fallback image %q", image)
	}
}
