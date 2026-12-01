package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/joho/godotenv"
)

// Config holds every runtime setting the API needs. Values come from the
// process environment, with backend/.env loaded first when present.
type Config struct {
	Env             string
	Port            string
	DatabaseURL     string
	SessionTTL      time.Duration
	CORSOrigins     []string
	MaxUploadBytes  int64
	DeepSeekAPIKey  string
	DeepSeekBaseURL string
	DeepSeekModel   string

	SerperAPIKey   string
	SerperBaseURL  string
	SerperCountry  string
	SerperLanguage string

	S3Endpoint   string
	S3AccessKey  string
	S3SecretKey  string
	S3Region     string
	S3Bucket     string
	S3PresignTTL time.Duration
}

// Load reads .env (if present) and then the environment. It returns a helpful
// error when a required value is missing.
func Load() (*Config, error) {
	// godotenv does not override variables that are already exported, so a
	// deployment can always win over the local file.
	_ = godotenv.Load(".env", "backend/.env", "../.env")

	cfg := &Config{
		Env:             env("APP_ENV", "development"),
		Port:            env("PORT", "8080"),
		DatabaseURL:     firstEnv("DATABASE_URL", "DATABASE_URL_POOLED"),
		SessionTTL:      durationHours("SESSION_TTL_HOURS", 720),
		CORSOrigins:     splitCSV(env("CORS_ORIGINS", "*")),
		MaxUploadBytes:  int64(envInt("MAX_UPLOAD_BYTES", 10<<20)),
		DeepSeekAPIKey:  os.Getenv("DEEPSEEK_API_KEY"),
		DeepSeekBaseURL: strings.TrimRight(env("DEEPSEEK_BASE_URL", "https://api.deepseek.com"), "/"),
		DeepSeekModel:   env("DEEPSEEK_MODEL", "deepseek-flash"),

		SerperAPIKey:   firstEnv("SERPER_API_KEY", "SERPER_DEV_API_KEY"),
		SerperBaseURL:  strings.TrimRight(env("SERPER_BASE_URL", "https://google.serper.dev"), "/"),
		SerperCountry:  env("SERPER_COUNTRY", "us"),
		SerperLanguage: env("SERPER_LANGUAGE", "en"),

		S3Endpoint:   os.Getenv("AWS_ENDPOINT_URL_S3"),
		S3AccessKey:  os.Getenv("AWS_ACCESS_KEY_ID"),
		S3SecretKey:  os.Getenv("AWS_SECRET_ACCESS_KEY"),
		S3Region:     env("AWS_REGION", "ap-southeast-1"),
		S3Bucket:     os.Getenv("S3_BUCKET"),
		S3PresignTTL: durationHours("S3_PRESIGN_TTL_HOURS", 1),
	}

	if cfg.DatabaseURL == "" {
		return nil, errors.New("DATABASE_URL (or DATABASE_URL_POOLED) is required")
	}
	if cfg.Port == "" {
		return nil, errors.New("PORT must not be empty")
	}
	if cfg.SessionTTL <= 0 {
		return nil, errors.New("SESSION_TTL_HOURS must be positive")
	}
	return cfg, nil
}

// StorageConfigured reports whether all S3 settings are present.
func (c *Config) StorageConfigured() bool {
	return c.S3Endpoint != "" && c.S3AccessKey != "" && c.S3SecretKey != "" && c.S3Bucket != ""
}

// DeepSeekConfigured reports whether the vision detector can be used.
func (c *Config) DeepSeekConfigured() bool {
	return c.DeepSeekAPIKey != ""
}

// SerperConfigured reports whether generated recipes can fetch image results.
func (c *Config) SerperConfigured() bool {
	return c.SerperAPIKey != ""
}

func env(key, fallback string) string {
	if value, ok := os.LookupEnv(key); ok && strings.TrimSpace(value) != "" {
		return strings.TrimSpace(value)
	}
	return fallback
}

func firstEnv(keys ...string) string {
	for _, key := range keys {
		if value := strings.TrimSpace(os.Getenv(key)); value != "" {
			return value
		}
	}
	return ""
}

func splitCSV(value string) []string {
	parts := strings.Split(value, ",")
	out := make([]string, 0, len(parts))
	for _, part := range parts {
		if part = strings.TrimSpace(part); part != "" {
			out = append(out, part)
		}
	}
	if len(out) == 0 {
		return []string{"*"}
	}
	return out
}

func envInt(key string, fallback int) int {
	raw := strings.TrimSpace(os.Getenv(key))
	if raw == "" {
		return fallback
	}
	value, err := strconv.Atoi(raw)
	if err != nil || value <= 0 {
		return fallback
	}
	return value
}

func durationHours(key string, fallback int) time.Duration {
	return time.Duration(envInt(key, fallback)) * time.Hour
}

// String returns a redacted summary safe for logs.
func (c *Config) String() string {
	return fmt.Sprintf("env=%s port=%s session_ttl=%s cors=%v deepseek=%t serper=%t storage=%t",
		c.Env, c.Port, c.SessionTTL, c.CORSOrigins, c.DeepSeekConfigured(), c.SerperConfigured(), c.StorageConfigured())
}
