package seed

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
	"golang.org/x/crypto/bcrypt"

	"picnic/backend/internal/config"
	"picnic/backend/internal/models"
	"picnic/backend/internal/services"
	"picnic/backend/internal/store"
)

// CommunityMember is a demo identity whose dishes are written by the same AI
// recipe generator the app uses. The pantry below is the fridge scan that
// drives the generation, so the resulting posts look like real app usage
// instead of hand-authored fixtures.
type CommunityMember struct {
	User            DemoUser
	Pantry          []string
	CaptionTemplate string
	AgeHours        int
	LikedBy         []string
}

var CommunityMembers = []CommunityMember{
	{
		User: DemoUser{
			Username:    "jules.cooks",
			Email:       "jules@picnic.app",
			DisplayName: "Jules Navarro",
			Role:        "user",
		},
		Pantry: []string{
			"eggs", "spinach", "cheddar cheese", "butter",
			"milk", "bread", "tomatoes", "garlic",
		},
		CaptionTemplate: "Fridge scan said eggs, spinach and the last of the cheddar, so breakfast-for-dinner it was. %s came out of it and I am not mad about it.",
		AgeHours:        2,
		LikedBy:         []string{"amara.eats", "ren.picnic", "tala.bites"},
	},
	{
		User: DemoUser{
			Username:    "amara.eats",
			Email:       "amara@picnic.app",
			DisplayName: "Amara Okafor",
			Role:        "user",
		},
		Pantry: []string{
			"chicken", "broccoli", "garlic", "rice",
			"ginger", "red onion", "soy sauce", "eggs",
		},
		CaptionTemplate: "Ran out of dinner ideas, opened the fridge, and let Picnic pick. %s, one pan, twenty-five minutes. Doing this again.",
		AgeHours:        5,
		LikedBy:         []string{"jules.cooks", "ren.picnic"},
	},
	{
		User: DemoUser{
			Username:    "ren.picnic",
			Email:       "ren@picnic.app",
			DisplayName: "Ren Castillo",
			Role:        "user",
		},
		Pantry: []string{
			"potatoes", "leeks", "cream", "parmesan cheese",
			"butter", "garlic", "thyme", "vegetable broth",
		},
		CaptionTemplate: "Sunday reset: cleaned out the fridge, scanned what was left, and this is what came back. %s with a hunk of bread.",
		AgeHours:        9,
		LikedBy:         []string{"amara.eats", "tala.bites", "jules.cooks"},
	},
	{
		User: DemoUser{
			Username:    "tala.bites",
			Email:       "tala@picnic.app",
			DisplayName: "Tala Mendoza",
			Role:        "user",
		},
		Pantry: []string{
			"tomatoes", "pasta", "garlic", "olive oil",
			"basil", "parmesan cheese", "butter", "chili flakes",
		},
		CaptionTemplate: "The tomatoes were about to turn, so I scanned them and got %s. The basil on top is non-negotiable.",
		AgeHours:        26,
		LikedBy:         []string{"jules.cooks", "amara.eats", "ren.picnic"},
	},
}

type communityWork struct {
	member      CommunityMember
	userID      uuid.UUID
	generated   []services.GeneratedRecipe
	imageURLs   []string
	existingID  uuid.UUID
	existingTit string
	existingImg string
}

// SeedCommunity adds a handful of demo accounts, stores the recipes the app's
// own DeepSeek generator writes from their pantries, and publishes one post per
// account. It is idempotent: a member who already has a post is left alone, and
// a member with generated recipes but no post reuses those recipes instead of
// generating more.
func SeedCommunity(ctx context.Context, pool *pgxpool.Pool, cfg *config.Config) error {
	if strings.TrimSpace(cfg.DeepSeekAPIKey) == "" {
		return errors.New("DEEPSEEK_API_KEY is required to generate community recipes")
	}

	hash, err := bcrypt.GenerateFromPassword([]byte(DemoPassword), bcrypt.DefaultCost)
	if err != nil {
		return err
	}

	users := make(map[string]uuid.UUID, len(CommunityMembers))
	work := make([]communityWork, 0, len(CommunityMembers))
	for _, member := range CommunityMembers {
		userID, err := ensureUser(ctx, pool, member.User, string(hash))
		if err != nil {
			return fmt.Errorf("seed community user %s: %w", member.User.Username, err)
		}
		users[member.User.Username] = userID
		if err := ensurePantry(ctx, pool, userID, member.Pantry); err != nil {
			return fmt.Errorf("seed community pantry %s: %w", member.User.Username, err)
		}

		var posts int
		if err := pool.QueryRow(ctx, `SELECT count(*) FROM posts WHERE author_id = $1`, userID).Scan(&posts); err != nil {
			return err
		}
		if posts > 0 {
			log.Printf("community seed: %s already has posts, skipping", member.User.Username)
			continue
		}

		item := communityWork{member: member, userID: userID}
		var recipes int
		if err := pool.QueryRow(ctx, `SELECT count(*) FROM recipes WHERE owner_id = $1`, userID).Scan(&recipes); err != nil {
			return err
		}
		if recipes > 0 {
			err := pool.QueryRow(ctx, `
				SELECT id, title, image_url FROM recipes
				WHERE owner_id = $1
				ORDER BY created_at ASC, id ASC
				LIMIT 1
			`, userID).Scan(&item.existingID, &item.existingTit, &item.existingImg)
			if err != nil {
				return err
			}
		}
		work = append(work, item)
	}

	// Generate before writing any recipes so a model failure cannot leave a
	// half-seeded community behind.
	if len(work) > 0 {
		generator := services.NewDeepSeekRecipeGenerator(cfg)
		for i := range work {
			if work[i].existingID != uuid.Nil {
				continue
			}
			log.Printf("community seed: generating recipes for %s", work[i].member.User.Username)
			result, err := generator.Generate(ctx, work[i].member.Pantry, nil, services.DefaultRecipeLimit)
			if err != nil {
				return fmt.Errorf("generate recipes for %s: %w", work[i].member.User.Username, err)
			}
			work[i].generated = result.Recipes
			work[i].imageURLs = findCommunityRecipeImages(ctx, cfg, result.Recipes)
		}
	}

	recipeStore := store.New(pool)
	for i := range work {
		item := &work[i]
		postedID := item.existingID
		postedTitle := item.existingTit
		postedImage := item.existingImg

		if postedID == uuid.Nil {
			saved := make([]*models.Recipe, 0, len(item.generated))
			for j, generated := range item.generated {
				created, err := recipeStore.CreateRecipe(ctx, item.userID, store.RecipeInput{
					Title:                generated.Title,
					ImageURL:             item.imageURLs[j],
					Description:          generated.Description,
					Difficulty:           generated.Difficulty,
					Kcal:                 generated.Kcal,
					ProteinGrams:         generated.ProteinGrams,
					FatGrams:             generated.FatGrams,
					Serving:              generated.Serving,
					EstimatedTimeMinutes: generated.EstimatedTimeMinutes,
					Ingredients:          generated.Ingredients,
					Steps:                generated.Steps,
				})
				if err != nil {
					return fmt.Errorf("save generated recipe %q for %s: %w", generated.Title, item.member.User.Username, err)
				}
				// Stagger creation so the library reads like a history of
				// scans rather than one batch insert.
				if _, err := pool.Exec(ctx, `
					UPDATE recipes SET created_at = now() - ($2 * interval '1 hour') WHERE id = $1
				`, created.ID, item.member.AgeHours+(j+1)*6); err != nil {
					return err
				}
				saved = append(saved, created)
			}

			// Prefer a ready-to-make dish for the post: it is the one the app
			// puts first and the one a real user is most likely to cook.
			ready, missing := services.ClassifyGeneratedRecipes(item.generated, item.member.Pantry)
			postIndex := -1
			switch {
			case len(ready) > 0:
				postIndex = generatedIndex(item.generated, ready[0].Title)
			case len(missing) > 0:
				postIndex = generatedIndex(item.generated, missing[0].Title)
			}
			if postIndex < 0 {
				return fmt.Errorf("generator returned no postable recipe for %s", item.member.User.Username)
			}
			postedID = saved[postIndex].ID
			postedTitle = saved[postIndex].Title
			postedImage = saved[postIndex].ImageURL
		}

		caption := fmt.Sprintf(item.member.CaptionTemplate, postedTitle)
		post, err := recipeStore.CreatePost(ctx, item.userID, postedID, &caption, []string{postedImage})
		if err != nil {
			return fmt.Errorf("create community post for %s: %w", item.member.User.Username, err)
		}
		if _, err := pool.Exec(ctx, `
			UPDATE posts
			SET created_at = now() - ($2 * interval '1 hour'), updated_at = now() - ($2 * interval '1 hour')
			WHERE id = $1
		`, post.ID, item.member.AgeHours); err != nil {
			return err
		}
		for _, username := range item.member.LikedBy {
			likerID, ok := users[username]
			if !ok {
				continue
			}
			if _, err := pool.Exec(ctx, `
				INSERT INTO post_likes (user_id, post_id, created_at)
				SELECT $1, $2, now()
				WHERE NOT EXISTS (SELECT 1 FROM post_likes WHERE user_id = $1 AND post_id = $2)
			`, likerID, post.ID); err != nil {
				return err
			}
		}
		log.Printf("community seed: %s posted %q", item.member.User.Username, postedTitle)
	}

	log.Printf("community seed complete: %d members, generated with deepseek", len(CommunityMembers))
	log.Printf("community login: jules@picnic.app / %s", DemoPassword)
	return nil
}

func findCommunityRecipeImages(ctx context.Context, cfg *config.Config, recipes []services.GeneratedRecipe) []string {
	images := make([]string, len(recipes))
	finder := services.NewSerperImageFinder(cfg)
	client := &http.Client{Timeout: 10 * time.Second}
	for i, recipe := range recipes {
		images[i] = services.GeneratedRecipeImage(recipe.Title, recipe.Ingredients)
		if !cfg.SerperConfigured() {
			continue
		}
		imageURL, err := finder.FindRecipeImage(ctx, recipe.Title, recipe.Ingredients)
		if err != nil || imageURL == "" {
			continue
		}
		if err := services.ValidateRecipeImageURL(ctx, client, imageURL); err != nil {
			continue
		}
		images[i] = imageURL
	}
	return images
}
func generatedIndex(recipes []services.GeneratedRecipe, title string) int {
	for i := range recipes {
		if recipes[i].Title == title {
			return i
		}
	}
	return -1
}
