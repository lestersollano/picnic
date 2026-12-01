package main

import (
	"context"
	"log"
	"time"

	"picnic/backend/internal/config"
	"picnic/backend/internal/database"
	"picnic/backend/internal/seed"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("config: %v", err)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()

	pool, err := database.Open(ctx, cfg.DatabaseURL)
	if err != nil {
		log.Fatalf("database: %v", err)
	}
	defer pool.Close()
	if err := database.EnsureSchema(ctx, pool); err != nil {
		log.Fatalf("schema: %v", err)
	}
	if err := seed.Run(ctx, pool); err != nil {
		log.Fatalf("seed: %v", err)
	}
}
