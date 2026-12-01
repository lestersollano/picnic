package database

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Open creates a small connection pool tuned for Neon's connection limits.
func Open(ctx context.Context, databaseURL string) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig(databaseURL)
	if err != nil {
		return nil, fmt.Errorf("parse DATABASE_URL: %w", err)
	}
	cfg.MaxConns = 8
	cfg.MinConns = 1
	cfg.MaxConnIdleTime = 5 * time.Minute
	cfg.MaxConnLifetime = 30 * time.Minute

	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, fmt.Errorf("create database pool: %w", err)
	}
	pingCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	if err := pool.Ping(pingCtx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("ping database: %w", err)
	}
	return pool, nil
}

// EnsureSchema verifies that 001.sql has already been applied. The API never
// creates or alters tables itself.
func EnsureSchema(ctx context.Context, pool *pgxpool.Pool) error {
	const query = `
		SELECT count(*)
		FROM information_schema.tables
		WHERE table_schema = 'public'
		  AND table_name = ANY($1)
	`
	required := []string{
		"users", "sessions", "items", "user_items", "user_photos", "recipes",
		"recipe_steps", "recipe_ingredients", "posts", "post_images",
		"post_likes", "post_reports",
	}
	var count int
	if err := pool.QueryRow(ctx, query, required).Scan(&count); err != nil {
		return fmt.Errorf("check schema: %w", err)
	}
	if count != len(required) {
		return fmt.Errorf("database is missing %d of %d tables from 001.sql; run backend/database/migrations/001.sql first", len(required)-count, len(required))
	}
	return nil
}
