package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"picnic/backend/internal/config"
	"picnic/backend/internal/database"
	"picnic/backend/internal/httpapi"
	"picnic/backend/internal/services"
	"picnic/backend/internal/storage"
	"picnic/backend/internal/store"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("config: %v", err)
	}
	log.Printf("starting picnic api (%s)", cfg)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	pool, err := database.Open(ctx, cfg.DatabaseURL)
	if err != nil {
		log.Fatalf("database: %v", err)
	}
	defer pool.Close()
	if err := database.EnsureSchema(ctx, pool); err != nil {
		log.Fatalf("schema: %v", err)
	}

	var detector services.Detector
	var generator services.RecipeGenerator
	if cfg.DeepSeekConfigured() {
		detector = services.NewDeepSeekDetector(cfg)
		generator = services.NewDeepSeekRecipeGenerator(cfg)
	} else {
		log.Printf("DEEPSEEK_API_KEY is empty; fridge scans and AI recipes will be unavailable")
	}

	var imageFinder services.RecipeImageFinder
	if cfg.SerperConfigured() {
		imageFinder = services.NewSerperImageFinder(cfg)
		log.Printf("Serper image search enabled")
	} else {
		log.Printf("SERPER_API_KEY is empty; AI recipes will use stock images")
	}

	var objectStorage *storage.S3
	if cfg.StorageConfigured() {
		objectStorage, err = storage.NewS3(ctx, storage.SettingsFromConfig(cfg))
		if err != nil {
			log.Printf("S3 disabled: %v", err)
			objectStorage = nil
		}
	} else {
		log.Printf("S3 settings are incomplete; uploads will be unavailable")
	}

	api := httpapi.New(cfg, store.New(pool), detector, generator, imageFinder, objectStorage)
	server := &http.Server{
		Addr:              ":" + cfg.Port,
		Handler:           api.Router(),
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       180 * time.Second,
		WriteTimeout:      180 * time.Second,
		IdleTimeout:       90 * time.Second,
	}

	go func() {
		log.Printf("listening on http://localhost:%s", cfg.Port)
		if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("server: %v", err)
		}
	}()

	<-ctx.Done()
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	if err := server.Shutdown(shutdownCtx); err != nil {
		log.Printf("shutdown: %v", err)
	}
	log.Printf("stopped")
}
