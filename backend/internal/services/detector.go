package services

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"picnic/backend/internal/config"
	"picnic/backend/internal/foodname"
	"picnic/backend/internal/models"
)

// ImageInput is one uploaded photo sent to the detector.
type ImageInput struct {
	Data     []byte
	MIMEType string
}

// Detector turns fridge photos into ingredient names.
type Detector interface {
	Detect(ctx context.Context, images []ImageInput, vocabulary []string) ([]models.DetectedItem, error)
}

// DeepSeekDetector calls the OpenAI-compatible DeepSeek chat completions API
// with image content parts. deepseek-flash is the multimodal model.
type DeepSeekDetector struct {
	apiKey  string
	baseURL string
	model   string
	client  *http.Client
}

func NewDeepSeekDetector(cfg *config.Config) *DeepSeekDetector {
	return &DeepSeekDetector{
		apiKey:  cfg.DeepSeekAPIKey,
		baseURL: cfg.DeepSeekBaseURL,
		model:   cfg.DeepSeekModel,
		client:  &http.Client{Timeout: 90 * time.Second},
	}
}

type contentPart struct {
	Type     string    `json:"type"`
	Text     string    `json:"text,omitempty"`
	ImageURL *imageURL `json:"image_url,omitempty"`
}

type imageURL struct {
	URL    string `json:"url"`
	Detail string `json:"detail,omitempty"`
}

type chatMessage struct {
	Role    string `json:"role"`
	Content any    `json:"content"`
}

type chatRequest struct {
	Model          string        `json:"model"`
	Messages       []chatMessage `json:"messages"`
	ResponseFormat any           `json:"response_format,omitempty"`
	Thinking       any           `json:"thinking,omitempty"`
	Temperature    float64       `json:"temperature"`
	MaxTokens      int           `json:"max_tokens"`
}

type chatResponse struct {
	Choices []struct {
		Message struct {
			Content string `json:"content"`
		} `json:"message"`
		FinishReason string `json:"finish_reason"`
	} `json:"choices"`
	Error *struct {
		Message string `json:"message"`
		Type    string `json:"type"`
	} `json:"error,omitempty"`
}

type detectionPayload struct {
	Items []struct {
		Name       string `json:"name"`
		Confidence string `json:"confidence"`
	} `json:"items"`
}

// Detect sends all photos in one request so the model can deduplicate across
// shelves and drawers.
func (d *DeepSeekDetector) Detect(ctx context.Context, images []ImageInput, vocabulary []string) ([]models.DetectedItem, error) {
	if d.apiKey == "" {
		return nil, errors.New("DEEPSEEK_API_KEY is not configured")
	}
	if len(images) == 0 {
		return nil, errors.New("no images supplied")
	}
	if len(images) > 6 {
		return nil, errors.New("at most 6 photos are supported")
	}

	parts := make([]contentPart, 0, len(images)+1)
	parts = append(parts, contentPart{
		Type: "text",
		Text: buildDetectionPrompt(vocabulary),
	})
	for _, image := range images {
		mime := image.MIMEType
		if mime == "" {
			mime = "image/jpeg"
		}
		parts = append(parts, contentPart{
			Type: "image_url",
			ImageURL: &imageURL{
				URL:    "data:" + mime + ";base64," + base64.StdEncoding.EncodeToString(image.Data),
				Detail: "high",
			},
		})
	}

	body, err := json.Marshal(chatRequest{
		Model: d.model,
		Messages: []chatMessage{
			{Role: "system", Content: detectionSystemPrompt},
			{Role: "user", Content: parts},
		},
		ResponseFormat: map[string]string{"type": "json_object"},
		Thinking:       map[string]string{"type": "disabled"},
		Temperature:    0,
		MaxTokens:      1500,
	})
	if err != nil {
		return nil, err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, d.baseURL+"/chat/completions", bytes.NewReader(body))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Authorization", "Bearer "+d.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := d.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("deepseek request: %w", err)
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil {
		return nil, err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, fmt.Errorf("deepseek returned %s: %s", resp.Status, truncate(string(raw), 500))
	}

	var parsed chatResponse
	if err := json.Unmarshal(raw, &parsed); err != nil {
		return nil, fmt.Errorf("decode deepseek response: %w", err)
	}
	if parsed.Error != nil {
		return nil, fmt.Errorf("deepseek error: %s", parsed.Error.Message)
	}
	if len(parsed.Choices) == 0 {
		return nil, errors.New("deepseek returned no choices")
	}
	content := strings.TrimSpace(parsed.Choices[0].Message.Content)
	if content == "" {
		return nil, errors.New("deepseek returned an empty response")
	}
	return parseDetectedItems(content)
}

func buildDetectionPrompt(vocabulary []string) string {
	var builder strings.Builder
	builder.WriteString("Identify the edible ingredients visible across these fridge/pantry photos.\n")
	builder.WriteString("Return JSON exactly in this shape: {\"items\":[{\"name\":\"eggs\",\"confidence\":\"high\"}]}\n")
	builder.WriteString("Rules:\n")
	builder.WriteString("- Maximum 25 ingredients, no duplicates.\n")
	builder.WriteString("- confidence must be \"high\" or \"low\". Use low for partially visible or uncertain items.\n")
	builder.WriteString("- Name only the generic ingredient, in lowercase. Never include a brand, quantity, unit, size, packaging, condition, preparation word, or description.\n")
	builder.WriteString("- Good names: milk, oil, olive oil, water, eggs, tomatoes, cheddar cheese, bell pepper.\n")
	builder.WriteString("- Bad names: spoiled milk, used oil, 3 spoons olive oil, bottled water, 2 medium tomatoes, diced, 80 g cheddar cheese, grated.\n")
	builder.WriteString("- Do not include utensils, cooked dishes, or non-food objects.\n")
	builder.WriteString("- If no edible ingredients are visible, return {\"items\":[]}.\n")
	if len(vocabulary) > 0 {
		if len(vocabulary) > 200 {
			vocabulary = vocabulary[:200]
		}
		builder.WriteString("Preferred vocabulary (use these exact names when an item matches): ")
		builder.WriteString(strings.Join(vocabulary, ", "))
		builder.WriteString(".\n")
	}
	return builder.String()
}

const detectionSystemPrompt = "You are an ingredient detection engine for a fridge-to-recipe app. " +
	"You only output valid JSON and never prose or markdown."

func parseDetectedItems(content string) ([]models.DetectedItem, error) {
	// JSON Output should be clean, but tolerate fences and stray prose.
	start := strings.Index(content, "{")
	end := strings.LastIndex(content, "}")
	if start < 0 || end <= start {
		return nil, fmt.Errorf("deepseek did not return a JSON object: %s", truncate(content, 200))
	}
	var payload detectionPayload
	if err := json.Unmarshal([]byte(content[start:end+1]), &payload); err != nil {
		return nil, fmt.Errorf("parse detected items: %w", err)
	}

	out := make([]models.DetectedItem, 0, len(payload.Items))
	seen := make(map[string]bool)
	for _, item := range payload.Items {
		name := foodname.Normalize(item.Name)
		if name == "" || len([]rune(name)) > 80 || seen[name] {
			continue
		}
		confidence := strings.ToLower(strings.TrimSpace(item.Confidence))
		if confidence != "low" {
			confidence = "high"
		}
		seen[name] = true
		out = append(out, models.DetectedItem{Name: name, Confidence: confidence})
		if len(out) == 25 {
			break
		}
	}
	return out, nil
}

func truncate(value string, max int) string {
	runes := []rune(value)
	if len(runes) <= max {
		return value
	}
	return string(runes[:max]) + "…"
}
