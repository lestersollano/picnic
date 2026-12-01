package services

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"sort"
	"strings"
	"time"

	"picnic/backend/internal/config"
)

// RecipeImageFinder finds a photo for an AI-generated recipe.
type RecipeImageFinder interface {
	FindRecipeImage(ctx context.Context, title string, ingredients []string) (string, error)
}

// SerperImageFinder uses Serper.dev's Google Images API to find a dish photo
// for each generated recipe. Serper handles the Google request and returns
// parsed image results.
type SerperImageFinder struct {
	apiKey   string
	baseURL  string
	country  string
	language string
	client   *http.Client
}

func NewSerperImageFinder(cfg *config.Config) *SerperImageFinder {
	baseURL := strings.TrimRight(cfg.SerperBaseURL, "/")
	if baseURL == "" {
		baseURL = "https://google.serper.dev"
	}
	country := cfg.SerperCountry
	if country == "" {
		country = "us"
	}
	language := cfg.SerperLanguage
	if language == "" {
		language = "en"
	}
	return &SerperImageFinder{
		apiKey:   cfg.SerperAPIKey,
		baseURL:  baseURL,
		country:  country,
		language: language,
		client:   &http.Client{Timeout: 30 * time.Second},
	}
}

type serperImageRequest struct {
	Query    string `json:"q"`
	Country  string `json:"gl,omitempty"`
	Language string `json:"hl,omitempty"`
}

type serperImage struct {
	Position     int    `json:"position"`
	Title        string `json:"title"`
	ImageURL     string `json:"imageUrl"`
	ImageWidth   int    `json:"imageWidth"`
	ImageHeight  int    `json:"imageHeight"`
	ThumbnailURL string `json:"thumbnailUrl"`
	Source       string `json:"source"`
	Link         string `json:"link"`
}

type serperImageResponse struct {
	Images  []serperImage `json:"images"`
	Message string        `json:"message"`
}

// FindRecipeImage returns the best usable Google Images result for a recipe.
func (f *SerperImageFinder) FindRecipeImage(ctx context.Context, title string, ingredients []string) (string, error) {
	if f.apiKey == "" {
		return "", errors.New("SERPER_API_KEY is not configured")
	}
	title = strings.Join(strings.Fields(strings.TrimSpace(title)), " ")
	if title == "" {
		return "", errors.New("recipe title is empty")
	}

	payload, err := json.Marshal(serperImageRequest{
		Query:    title + " recipe",
		Country:  f.country,
		Language: f.language,
	})
	if err != nil {
		return "", err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, f.baseURL+"/images", bytes.NewReader(payload))
	if err != nil {
		return "", err
	}
	req.Header.Set("X-API-KEY", f.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := f.client.Do(req)
	if err != nil {
		return "", fmt.Errorf("serper images request: %w", err)
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
	if err != nil {
		return "", err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return "", fmt.Errorf("serper images returned %s: %s", resp.Status, truncate(string(raw), 400))
	}

	var parsed serperImageResponse
	if err := json.Unmarshal(raw, &parsed); err != nil {
		return "", fmt.Errorf("decode serper images response: %w", err)
	}
	if parsed.Message != "" && len(parsed.Images) == 0 {
		return "", fmt.Errorf("serper images error: %s", parsed.Message)
	}
	image, err := pickSerperImage(parsed.Images)
	if err != nil {
		return "", err
	}
	return image, nil
}

// pickSerperImage prefers high-resolution image URLs and falls back to the
// thumbnail when a result has no usable full-size image.
func pickSerperImage(images []serperImage) (string, error) {
	ordered := append([]serperImage(nil), images...)
	sort.SliceStable(ordered, func(i, j int) bool {
		return ordered[i].Position < ordered[j].Position
	})

	var fallback string
	for _, img := range ordered {
		imageURL := strings.TrimSpace(img.ImageURL)
		thumbnailURL := strings.TrimSpace(img.ThumbnailURL)
		candidate := imageURL
		if !isHTTPImageURL(candidate) {
			candidate = thumbnailURL
		}
		if !isHTTPImageURL(candidate) {
			continue
		}
		if img.ImageWidth >= 600 && img.ImageHeight >= 400 {
			return candidate, nil
		}
		if fallback == "" {
			fallback = candidate
		}
	}
	if fallback != "" {
		return fallback, nil
	}
	return "", errors.New("serper returned no usable images")
}

func isHTTPImageURL(raw string) bool {
	if raw == "" || strings.HasPrefix(raw, "data:") {
		return false
	}
	parsed, err := url.Parse(raw)
	if err != nil {
		return false
	}
	return (parsed.Scheme == "http" || parsed.Scheme == "https") && parsed.Host != ""
}
