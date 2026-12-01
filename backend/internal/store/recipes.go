package store

import (
	"context"
	"database/sql"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/foodname"
	"picnic/backend/internal/models"
)

const recipeColumns = `r.id, r.title, r.image_url, r.kcal, r.grams_protein, r.grams_fat,
	r.description, r.difficulty, r.owner_id, r.serving,
	r.estimated_time_minutes, r.created_at`

// RecipeInput is the validated payload for creating a recipe.
type RecipeInput struct {
	Title                string
	ImageURL             string
	Description          string
	Difficulty           string
	Kcal                 int
	ProteinGrams         int
	FatGrams             int
	Serving              int
	EstimatedTimeMinutes int
	Ingredients          []string
	Steps                []string
}

func scanRecipe(row pgx.Row) (*models.Recipe, error) {
	var recipe models.Recipe
	var owner models.UserSummary
	var avatar sql.NullString
	err := row.Scan(
		&recipe.ID, &recipe.Title, &recipe.ImageURL, &recipe.Kcal,
		&recipe.ProteinGrams, &recipe.FatGrams, &recipe.Description,
		&recipe.Difficulty, &recipe.OwnerID, &recipe.Serving,
		&recipe.EstimatedTimeMinutes, &recipe.CreatedAt,
		&recipe.IsMine, &recipe.LikedByMe,
		&owner.ID, &owner.Username, &owner.DisplayName, &avatar,
	)
	if err != nil {
		return nil, err
	}
	owner.AvatarURL = nullString(avatar)
	recipe.Owner = &owner
	recipe.Ingredients = []models.Ingredient{}
	recipe.Steps = []models.RecipeStep{}
	return &recipe, nil
}

// ListRecipes returns recipes newest-first, optionally filtered by title.
//
// A recipe is visible to a viewer when the viewer owns it or when any post
// references it. Posting is therefore the explicit act that makes a recipe
// public; unshared recipes stay private to their owner.
func (s *Store) ListRecipes(ctx context.Context, search string, limit, offset int, viewerID uuid.UUID) ([]models.Recipe, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT `+recipeColumns+`,
		       (r.owner_id = $4) AS is_mine,
		       EXISTS (
				SELECT 1 FROM posts p
				JOIN post_likes pl ON pl.post_id = p.id
				WHERE p.recipe_id = r.id AND pl.user_id = $4
		       ) AS liked_by_me,
		       u.id, u.username, u.display_name, u.avatar_url
		FROM recipes r
		JOIN users u ON u.id = r.owner_id
		WHERE ($1 = '' OR r.title ILIKE '%' || $1 || '%')
		  AND (
			r.owner_id = $4
			OR EXISTS (SELECT 1 FROM posts p WHERE p.recipe_id = r.id)
		  )
		ORDER BY r.created_at DESC, r.id DESC
		LIMIT $2 OFFSET $3
	`, strings.TrimSpace(search), limit, offset, viewerID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	recipes := make([]models.Recipe, 0)
	for rows.Next() {
		recipe, err := scanRecipe(rows)
		if err != nil {
			return nil, err
		}
		recipes = append(recipes, *recipe)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if err := s.loadRecipeDetails(ctx, recipes); err != nil {
		return nil, err
	}
	return recipes, nil
}

// GetRecipe returns one full recipe visible to the viewer, or pgx.ErrNoRows.
func (s *Store) GetRecipe(ctx context.Context, id, viewerID uuid.UUID) (*models.Recipe, error) {
	row := s.pool.QueryRow(ctx, `
		SELECT `+recipeColumns+`,
		       (r.owner_id = $2) AS is_mine,
		       EXISTS (
				SELECT 1 FROM posts p
				JOIN post_likes pl ON pl.post_id = p.id
				WHERE p.recipe_id = r.id AND pl.user_id = $2
		       ) AS liked_by_me,
		       u.id, u.username, u.display_name, u.avatar_url
		FROM recipes r
		JOIN users u ON u.id = r.owner_id
		WHERE r.id = $1
		  AND (
			r.owner_id = $2
			OR EXISTS (SELECT 1 FROM posts p WHERE p.recipe_id = r.id)
		  )
	`, id, viewerID)
	recipe, err := scanRecipe(row)
	if err != nil {
		return nil, err
	}
	list := []models.Recipe{*recipe}
	if err := s.loadRecipeDetails(ctx, list); err != nil {
		return nil, err
	}
	return &list[0], nil
}

func (s *Store) loadRecipeDetails(ctx context.Context, recipes []models.Recipe) error {
	if len(recipes) == 0 {
		return nil
	}
	ids := make([]uuid.UUID, 0, len(recipes))
	index := make(map[uuid.UUID]int, len(recipes))
	for i := range recipes {
		ids = append(ids, recipes[i].ID)
		index[recipes[i].ID] = i
	}

	rows, err := s.pool.Query(ctx, `
		SELECT ri.recipe_id, i.id, i.name
		FROM recipe_ingredients ri
		JOIN items i ON i.id = ri.item_id
		WHERE ri.recipe_id = ANY($1)
		ORDER BY i.name
	`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var recipeID uuid.UUID
		var ingredient models.Ingredient
		if err := rows.Scan(&recipeID, &ingredient.ID, &ingredient.Name); err != nil {
			rows.Close()
			return err
		}
		i := index[recipeID]
		recipes[i].Ingredients = append(recipes[i].Ingredients, ingredient)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	stepRows, err := s.pool.Query(ctx, `
		SELECT recipe_id, id, sequence, instruction
		FROM recipe_steps
		WHERE recipe_id = ANY($1)
		ORDER BY sequence, id
	`, ids)
	if err != nil {
		return err
	}
	defer stepRows.Close()
	for stepRows.Next() {
		var recipeID uuid.UUID
		var step models.RecipeStep
		if err := stepRows.Scan(&recipeID, &step.ID, &step.Sequence, &step.Instruction); err != nil {
			return err
		}
		i := index[recipeID]
		recipes[i].Steps = append(recipes[i].Steps, step)
	}
	return stepRows.Err()
}

// CreateRecipe inserts the recipe, its ingredient links and its ordered steps.
func (s *Store) CreateRecipe(ctx context.Context, ownerID uuid.UUID, input RecipeInput) (*models.Recipe, error) {
	var recipeID uuid.UUID
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `
			INSERT INTO recipes
				(title, image_url, kcal, grams_protein, grams_fat, description,
				 difficulty, owner_id, serving, estimated_time_minutes, created_at)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, now())
			RETURNING id
		`, input.Title, input.ImageURL, input.Kcal, input.ProteinGrams,
			input.FatGrams, input.Description, input.Difficulty, ownerID,
			input.Serving, input.EstimatedTimeMinutes).Scan(&recipeID)
		if err != nil {
			return err
		}

		seen := make(map[string]bool)
		for _, name := range input.Ingredients {
			normalized := foodname.Normalize(name)
			if normalized == "" || seen[normalized] {
				continue
			}
			seen[normalized] = true
			itemID, _, err := resolveOrCreateItem(ctx, tx, normalized)
			if err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `
				INSERT INTO recipe_ingredients (item_id, recipe_id) VALUES ($1, $2)
			`, itemID, recipeID); err != nil {
				return err
			}
		}

		for i, instruction := range input.Steps {
			instruction = strings.TrimSpace(instruction)
			if instruction == "" {
				continue
			}
			if _, err := tx.Exec(ctx, `
				INSERT INTO recipe_steps (instruction, sequence, recipe_id)
				VALUES ($1, $2, $3)
			`, instruction, i+1, recipeID); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetRecipe(ctx, recipeID, ownerID)
}

// DeleteRecipe removes a recipe owned by ownerID. The database cascades the
// delete to its ingredients, steps and any posts that share it. Ownership is
// enforced by the caller.
func (s *Store) DeleteRecipe(ctx context.Context, id, ownerID uuid.UUID) error {
	tag, err := s.pool.Exec(ctx, `DELETE FROM recipes WHERE id = $1 AND owner_id = $2`, id, ownerID)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return pgx.ErrNoRows
	}
	return nil
}

func resolveOrCreateItem(ctx context.Context, db DBTX, name string) (uuid.UUID, string, error) {
	name = foodname.Normalize(name)
	if name == "" {
		return uuid.Nil, "", errors.New("item name is empty")
	}
	if len([]rune(name)) > 120 {
		name = string([]rune(name)[:120])
	}
	var id uuid.UUID
	var storedName string
	err := db.QueryRow(ctx, `
		SELECT id, name FROM items
		WHERE lower(name) = lower($1)
		ORDER BY id
		LIMIT 1
	`, name).Scan(&id, &storedName)
	if err == nil {
		return id, storedName, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, "", err
	}
	err = db.QueryRow(ctx, `
		INSERT INTO items (name) VALUES ($1) RETURNING id, name
	`, name).Scan(&id, &storedName)
	return id, storedName, err
}

// ListItemNames returns the catalog vocabulary used to steer vision detection.
func (s *Store) ListItemNames(ctx context.Context) ([]string, error) {
	rows, err := s.pool.Query(ctx, `SELECT name FROM items ORDER BY name`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	names := make([]string, 0)
	for rows.Next() {
		var name string
		if err := rows.Scan(&name); err != nil {
			return nil, err
		}
		names = append(names, name)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	// Old rows may still contain quantities or descriptions. Normalize the
	// vocabulary before it reaches the vision prompt so stale names cannot
	// steer new detections back toward non-generic labels.
	return foodname.NormalizeAll(names), nil
}

// ListPantry returns the signed-in user's saved ingredients.
func (s *Store) ListPantry(ctx context.Context, userID uuid.UUID) ([]models.PantryItem, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT i.id, i.name
		FROM user_items ui
		JOIN items i ON i.id = ui.item_id
		WHERE ui.user_id = $1
		ORDER BY i.name
	`, userID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	items := make([]models.PantryItem, 0)
	for rows.Next() {
		var item models.PantryItem
		if err := rows.Scan(&item.ID, &item.Name); err != nil {
			return nil, err
		}
		items = append(items, item)
	}
	return items, rows.Err()
}

// ReplacePantry replaces the user's pantry with the supplied names. Duplicate
// names and duplicate user_items rows are collapsed.
func (s *Store) ReplacePantry(ctx context.Context, userID uuid.UUID, names []string) ([]models.PantryItem, error) {
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `DELETE FROM user_items WHERE user_id = $1`, userID); err != nil {
			return err
		}
		seen := make(map[string]bool)
		for _, name := range names {
			normalized := foodname.Normalize(name)
			if normalized == "" || seen[normalized] {
				continue
			}
			seen[normalized] = true
			itemID, _, err := resolveOrCreateItem(ctx, tx, normalized)
			if err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `
				INSERT INTO user_items (user_id, item_id)
				SELECT $1, $2
				WHERE NOT EXISTS (
					SELECT 1 FROM user_items WHERE user_id = $1 AND item_id = $2
				)
			`, userID, itemID); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.ListPantry(ctx, userID)
}

// InsertUserPhoto records a fridge photo for the signed-in user and the scan
// that produced it.
func (s *Store) InsertUserPhoto(ctx context.Context, userID, scanID uuid.UUID, imageURL string) (uuid.UUID, error) {
	var id uuid.UUID
	err := s.pool.QueryRow(ctx, `
		INSERT INTO user_photos (user_id, scan_id, image_url) VALUES ($1, $2, $3) RETURNING id
	`, userID, scanID, imageURL).Scan(&id)
	return id, err
}

// PromoteLatestFridgeScan makes the newest scan the one whose photos appear on
// the pantry page. It is called from the AI recipe step, so taking fresh photos
// alone does not replace the current images.
func (s *Store) PromoteLatestFridgeScan(ctx context.Context, userID uuid.UUID) error {
	_, err := s.pool.Exec(ctx, `
		UPDATE users
		SET current_fridge_scan_id = COALESCE(
			(
				SELECT scan_id
				FROM user_photos
				WHERE user_id = $1 AND scan_id IS NOT NULL
				ORDER BY created_at DESC
				LIMIT 1
			),
			current_fridge_scan_id
		)
		WHERE id = $1
	`, userID)
	return err
}

// ListCurrentFridgePhotos returns the photos from the scan the pantry page is
// currently showing, in the order they were taken.
func (s *Store) ListCurrentFridgePhotos(ctx context.Context, userID uuid.UUID, limit int) ([]models.PostImage, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT p.id, p.image_url
		FROM user_photos p
		JOIN users u ON u.id = p.user_id
		WHERE p.user_id = $1
		  AND p.scan_id IS NOT NULL
		  AND p.scan_id = u.current_fridge_scan_id
		ORDER BY p.created_at ASC
		LIMIT $2
	`, userID, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	photos := make([]models.PostImage, 0, limit)
	for rows.Next() {
		var photo models.PostImage
		if err := rows.Scan(&photo.ID, &photo.ImageURL); err != nil {
			return nil, err
		}
		photo.Sequence = len(photos)
		photos = append(photos, photo)
	}
	return photos, rows.Err()
}

// CanAccessRecipe is used by post creation so a user cannot publish a recipe
// that is private to somebody else.
func (s *Store) CanAccessRecipe(ctx context.Context, id, viewerID uuid.UUID) (bool, error) {
	var exists bool
	err := s.pool.QueryRow(ctx, `
		SELECT EXISTS(
			SELECT 1 FROM recipes r
			WHERE r.id = $1
			  AND (
				r.owner_id = $2
				OR EXISTS (SELECT 1 FROM posts p WHERE p.recipe_id = r.id)
			  )
		)
	`, id, viewerID).Scan(&exists)
	return exists, err
}
