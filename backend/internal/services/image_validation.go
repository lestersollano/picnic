package services

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"
)

const recipeImageProbeTimeout = 8 * time.Second

// ValidateRecipeImageURL checks that a candidate recipe photo can actually be
// loaded as an image. Google Images results can point at hotlink-protected
// pages, expired links or HTML error pages; catching those here lets the
// generator save a stock photo fallback instead of a URL that renders broken
// in the app.
func ValidateRecipeImageURL(ctx context.Context, client *http.Client, raw string) error {
	raw = strings.TrimSpace(raw)
	if !isHTTPImageURL(raw) {
		return errors.New("image URL is not a valid HTTP(S) image URL")
	}
	if client == nil {
		client = &http.Client{Timeout: recipeImageProbeTimeout}
	}

	probeCtx, cancel := context.WithTimeout(ctx, recipeImageProbeTimeout)
	defer cancel()

	req, err := http.NewRequestWithContext(probeCtx, http.MethodGet, raw, nil)
	if err != nil {
		return fmt.Errorf("build image probe request: %w", err)
	}
	// Only fetch the first byte so validation stays cheap even for large photos.
	req.Header.Set("Range", "bytes=0-0")
	req.Header.Set("Accept", "image/*")
	req.Header.Set("User-Agent", "Mozilla/5.0 (compatible; PicnicRecipeImageCheck/1.0)")

	resp, err := client.Do(req)
	if err != nil {
		return fmt.Errorf("load image: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode < http.StatusOK || resp.StatusCode >= http.StatusMultipleChoices {
		return fmt.Errorf("image returned %s", resp.Status)
	}
	contentType := strings.ToLower(strings.TrimSpace(resp.Header.Get("Content-Type")))
	if contentType != "" &&
		!strings.HasPrefix(contentType, "image/") &&
		!strings.Contains(contentType, "octet-stream") {
		return fmt.Errorf("image returned content type %q", contentType)
	}
	return nil
}
