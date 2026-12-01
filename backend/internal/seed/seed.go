package seed

import (
	"context"
	"errors"
	"fmt"
	"log"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"golang.org/x/crypto/bcrypt"
)

// Run inserts demo users, items, recipes, posts and pantry data. It is
// idempotent: re-running it does not duplicate demo rows.
func Run(ctx context.Context, pool *pgxpool.Pool) error {
	hash, err := bcrypt.GenerateFromPassword([]byte(DemoPassword), bcrypt.DefaultCost)
	if err != nil {
		return err
	}

	users := make(map[string]uuid.UUID, len(DemoUsers))
	for _, demo := range DemoUsers {
		id, err := ensureUser(ctx, pool, demo, string(hash))
		if err != nil {
			return fmt.Errorf("seed user %s: %w", demo.Username, err)
		}
		users[demo.Username] = id
	}

	items := make(map[string]uuid.UUID)
	for _, recipe := range DemoRecipes {
		for _, name := range recipe.Ingredients {
			if _, ok := items[normalize(name)]; ok {
				continue
			}
			id, err := ensureItem(ctx, pool, name)
			if err != nil {
				return fmt.Errorf("seed item %s: %w", name, err)
			}
			items[normalize(name)] = id
		}
	}
	for _, name := range DemoPantry {
		if _, ok := items[normalize(name)]; ok {
			continue
		}
		id, err := ensureItem(ctx, pool, name)
		if err != nil {
			return err
		}
		items[normalize(name)] = id
	}

	recipes := make(map[string]uuid.UUID)
	for i, recipe := range DemoRecipes {
		id, err := ensureRecipe(ctx, pool, users["maya_cooks"], recipe, i)
		if err != nil {
			return fmt.Errorf("seed recipe %s: %w", recipe.Title, err)
		}
		recipes[recipe.Title] = id
	}

	for _, post := range DemoPosts {
		if _, err := ensurePost(ctx, pool, users, recipes, post); err != nil {
			return fmt.Errorf("seed post %s: %w", post.Author, err)
		}
	}

	if err := ensurePantry(ctx, pool, users["maya_cooks"], DemoPantry); err != nil {
		return fmt.Errorf("seed pantry: %w", err)
	}
	if err := ensureDemoReport(ctx, pool, users, recipes); err != nil {
		return fmt.Errorf("seed report: %w", err)
	}

	log.Printf("seed complete: %d demo users, %d recipes, %d posts", len(DemoUsers), len(DemoRecipes), len(DemoPosts))
	log.Printf("demo login: maya@picnic.app / %s (admin: admin@picnic.app / %s)", DemoPassword, DemoPassword)
	return nil
}

func ensureUser(ctx context.Context, pool *pgxpool.Pool, demo DemoUser, hash string) (uuid.UUID, error) {
	var id uuid.UUID
	err := pool.QueryRow(ctx, `SELECT id FROM users WHERE lower(username) = lower($1)`, demo.Username).Scan(&id)
	if err == nil {
		if demo.Role == "admin" {
			_, _ = pool.Exec(ctx, `UPDATE users SET role = 'admin', updated_at = now() WHERE id = $1`, id)
		}
		return id, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, err
	}
	err = pool.QueryRow(ctx, `
		INSERT INTO users (username, email, password_hash, display_name, role)
		VALUES ($1, $2, $3, $4, $5)
		RETURNING id
	`, demo.Username, demo.Email, hash, demo.DisplayName, demo.Role).Scan(&id)
	return id, err
}

func ensureItem(ctx context.Context, pool *pgxpool.Pool, name string) (uuid.UUID, error) {
	var id uuid.UUID
	err := pool.QueryRow(ctx, `
		SELECT id FROM items WHERE lower(name) = lower($1) ORDER BY id LIMIT 1
	`, strings.TrimSpace(name)).Scan(&id)
	if err == nil {
		return id, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, err
	}
	err = pool.QueryRow(ctx, `INSERT INTO items (name) VALUES ($1) RETURNING id`, strings.TrimSpace(name)).Scan(&id)
	return id, err
}

func ensureRecipe(ctx context.Context, pool *pgxpool.Pool, owner uuid.UUID, recipe DemoRecipe, index int) (uuid.UUID, error) {
	var id uuid.UUID
	err := pool.QueryRow(ctx, `
		SELECT id FROM recipes WHERE owner_id = $1 AND title = $2 LIMIT 1
	`, owner, recipe.Title).Scan(&id)
	if err == nil {
		return id, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, err
	}

	createdAt := time.Now().Add(-time.Duration(index+1) * 24 * time.Hour)
	err = pool.QueryRow(ctx, `
		INSERT INTO recipes
			(title, image_url, kcal, grams_protein, grams_fat, description,
			 difficulty, owner_id, serving, estimated_time_minutes, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
		RETURNING id
	`, recipe.Title, recipe.ImageURL, recipe.Kcal, recipe.ProteinGrams,
		recipe.FatGrams, recipe.Description, recipe.Difficulty, owner,
		recipe.Serving, recipe.EstimatedTimeMinutes, createdAt).Scan(&id)
	if err != nil {
		return uuid.Nil, err
	}

	for _, name := range recipe.Ingredients {
		itemID, err := ensureItem(ctx, pool, name)
		if err != nil {
			return uuid.Nil, err
		}
		if _, err := pool.Exec(ctx, `
			INSERT INTO recipe_ingredients (item_id, recipe_id) VALUES ($1, $2)
		`, itemID, id); err != nil {
			return uuid.Nil, err
		}
	}
	for i, instruction := range recipe.Steps {
		if _, err := pool.Exec(ctx, `
			INSERT INTO recipe_steps (instruction, sequence, recipe_id) VALUES ($1, $2, $3)
		`, instruction, i+1, id); err != nil {
			return uuid.Nil, err
		}
	}
	return id, nil
}

func ensurePost(ctx context.Context, pool *pgxpool.Pool, users, recipes map[string]uuid.UUID, post DemoPost) (uuid.UUID, error) {
	authorID, ok := users[post.Author]
	if !ok {
		return uuid.Nil, fmt.Errorf("unknown author %s", post.Author)
	}
	recipeID, ok := recipes[post.Recipe]
	if !ok {
		return uuid.Nil, fmt.Errorf("unknown recipe %s", post.Recipe)
	}
	ageHours := post.AgeHours
	if ageHours <= 0 {
		ageHours = 1
	}
	var id uuid.UUID
	err := pool.QueryRow(ctx, `
		SELECT id FROM posts WHERE author_id = $1 AND caption = $2 LIMIT 1
	`, authorID, post.Caption).Scan(&id)
	if err == nil {
		// Keep demo ordering stable across repeated seed runs.
		_, _ = pool.Exec(ctx, `
			UPDATE posts SET created_at = now() - ($2 * interval '1 hour'), updated_at = now()
			WHERE id = $1
		`, id, ageHours)
		return id, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, err
	}
	err = pool.QueryRow(ctx, `
		INSERT INTO posts (author_id, recipe_id, caption, created_at, updated_at)
		VALUES ($1, $2, $3, now() - ($4 * interval '1 hour'), now())
		RETURNING id
	`, authorID, recipeID, post.Caption, ageHours).Scan(&id)
	if err != nil {
		return uuid.Nil, err
	}
	for i, image := range post.Images {
		if _, err := pool.Exec(ctx, `
			INSERT INTO post_images (image_url, post_id, sequence) VALUES ($1, $2, $3)
		`, image, id, i); err != nil {
			return uuid.Nil, err
		}
	}
	for _, username := range post.LikedBy {
		userID, ok := users[username]
		if !ok {
			continue
		}
		_, _ = pool.Exec(ctx, `
			INSERT INTO post_likes (user_id, post_id, created_at)
			SELECT $1, $2, now()
			WHERE NOT EXISTS (SELECT 1 FROM post_likes WHERE user_id = $1 AND post_id = $2)
		`, userID, id)
	}
	return id, nil
}

func ensurePantry(ctx context.Context, pool *pgxpool.Pool, userID uuid.UUID, names []string) error {
	var count int
	if err := pool.QueryRow(ctx, `SELECT count(*) FROM user_items WHERE user_id = $1`, userID).Scan(&count); err != nil {
		return err
	}
	if count > 0 {
		return nil
	}
	for _, name := range names {
		itemID, err := ensureItem(ctx, pool, name)
		if err != nil {
			return err
		}
		if _, err := pool.Exec(ctx, `
			INSERT INTO user_items (user_id, item_id) VALUES ($1, $2)
		`, userID, itemID); err != nil {
			return err
		}
	}
	return nil
}

func ensureDemoReport(ctx context.Context, pool *pgxpool.Pool, users, recipes map[string]uuid.UUID) error {
	_ = recipes
	reporterID, ok := users["sam_j"]
	if !ok {
		return nil
	}
	var postID uuid.UUID
	err := pool.QueryRow(ctx, `
		SELECT id FROM posts WHERE caption LIKE 'Fridge clean-out fried rice%' LIMIT 1
	`).Scan(&postID)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	var exists bool
	if err := pool.QueryRow(ctx, `
		SELECT EXISTS(SELECT 1 FROM post_reports WHERE post_id = $1 AND reporter_id = $2)
	`, postID, reporterID).Scan(&exists); err != nil {
		return err
	}
	if exists {
		return nil
	}
	_, err = pool.Exec(ctx, `
		INSERT INTO post_reports (post_id, reason, reporter_id, created_at, updated_at, status)
		VALUES ($1, $2, $3, now(), now(), 'pending')
	`, postID, "Spam or misleading caption", reporterID)
	return err
}

func normalize(value string) string {
	return strings.Join(strings.Fields(strings.ToLower(strings.TrimSpace(value))), " ")
}
