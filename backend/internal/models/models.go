package models

import (
	"time"

	"github.com/google/uuid"
)

// User is the full account row. Email and role are only returned to the account
// owner (or an admin), never in public feed data.
type User struct {
	ID               uuid.UUID `json:"id"`
	Username         string    `json:"username"`
	Email            string    `json:"email"`
	DisplayName      string    `json:"displayName"`
	AvatarURL        *string   `json:"avatarUrl,omitempty"`
	Role             string    `json:"role"`
	IsDoneOnboarding bool      `json:"isDoneOnboarding"`
	PasswordHash     string    `json:"-"`
	CreatedAt        time.Time `json:"createdAt"`
	UpdatedAt        time.Time `json:"updatedAt"`
}

// UserSummary is the public shape of a user embedded in posts and recipes.
type UserSummary struct {
	ID          uuid.UUID `json:"id"`
	Username    string    `json:"username"`
	DisplayName string    `json:"displayName"`
	AvatarURL   *string   `json:"avatarUrl,omitempty"`
}

func (u User) Summary() UserSummary {
	return UserSummary{ID: u.ID, Username: u.Username, DisplayName: u.DisplayName, AvatarURL: u.AvatarURL}
}

// Ingredient is a catalog item attached to a recipe.
type Ingredient struct {
	ID   uuid.UUID `json:"id"`
	Name string    `json:"name"`
}

// RecipeStep is one ordered instruction.
type RecipeStep struct {
	ID          uuid.UUID `json:"id"`
	Sequence    int       `json:"sequence"`
	Instruction string    `json:"instruction"`
}

// Recipe is the full recipe representation returned by the API.
type Recipe struct {
	ID                   uuid.UUID    `json:"id"`
	Title                string       `json:"title"`
	ImageURL             string       `json:"imageUrl"`
	Kcal                 int          `json:"kcal"`
	ProteinGrams         int          `json:"proteinGrams"`
	FatGrams             int          `json:"fatGrams"`
	Description          string       `json:"description"`
	Difficulty           string       `json:"difficulty"`
	OwnerID              uuid.UUID    `json:"ownerId"`
	Serving              int          `json:"serving"`
	EstimatedTimeMinutes int          `json:"estimatedTimeMinutes"`
	CreatedAt            time.Time    `json:"createdAt"`
	Owner                *UserSummary `json:"owner,omitempty"`
	IsMine               bool         `json:"isMine"`
	LikedByMe            bool         `json:"likedByMe"`
	Ingredients          []Ingredient `json:"ingredients"`
	Steps                []RecipeStep `json:"steps"`
}

// RecipeSummary is the compact recipe card embedded in a feed post.
type RecipeSummary struct {
	ID                   uuid.UUID `json:"id"`
	Title                string    `json:"title"`
	ImageURL             string    `json:"imageUrl"`
	Kcal                 int       `json:"kcal"`
	ProteinGrams         int       `json:"proteinGrams"`
	FatGrams             int       `json:"fatGrams"`
	Difficulty           string    `json:"difficulty"`
	Serving              int       `json:"serving"`
	EstimatedTimeMinutes int       `json:"estimatedTimeMinutes"`
}

// SuggestedRecipe adds the pantry comparison to a recipe.
type SuggestedRecipe struct {
	Recipe
	IngredientsUsed    []string `json:"ingredientsUsed"`
	IngredientsMissing []string `json:"ingredientsMissing"`
}

// PostImage is one image attached to a post. ImageURL is the stored reference;
// the HTTP layer resolves s3:// references to presigned URLs.
type PostImage struct {
	ID       uuid.UUID `json:"id"`
	ImageURL string    `json:"imageUrl"`
	Sequence int       `json:"sequence"`
}

// Post is one feed item.
type Post struct {
	ID               uuid.UUID     `json:"id"`
	Caption          *string       `json:"caption,omitempty"`
	Author           UserSummary   `json:"author"`
	Recipe           RecipeSummary `json:"recipe"`
	Images           []PostImage   `json:"images"`
	LikeCount        int           `json:"likeCount"`
	LikedByMe        bool          `json:"likedByMe"`
	IsMine           bool          `json:"isMine"`
	IsRemovedByAdmin bool          `json:"isRemovedByAdmin"`
	CreatedAt        time.Time     `json:"createdAt"`
	UpdatedAt        time.Time     `json:"updatedAt"`
}

// PostReport is an admin-facing report row.
type PostReport struct {
	ID         uuid.UUID   `json:"id"`
	PostID     uuid.UUID   `json:"postId"`
	Post       *Post       `json:"post,omitempty"`
	Reason     string      `json:"reason"`
	ReporterID uuid.UUID   `json:"reporterId"`
	Reporter   UserSummary `json:"reporter"`
	Status     string      `json:"status"`
	CreatedAt  time.Time   `json:"createdAt"`
	UpdatedAt  time.Time   `json:"updatedAt"`
}

// DetectedItem is one ingredient returned by the vision detector.
type DetectedItem struct {
	Name       string `json:"name"`
	Confidence string `json:"confidence"`
}

// RecipeSource is one web result the recipe generator consulted.
type RecipeSource struct {
	Title string `json:"title"`
	URL   string `json:"url"`
}

// ScanResult is the payload returned by POST /fridge/scan.
type ScanResult struct {
	Items  []DetectedItem `json:"items"`
	Photos []PostImage    `json:"photos"`
}

// PantryItem is one item in the signed-in user's pantry.
type PantryItem struct {
	ID   uuid.UUID `json:"id"`
	Name string    `json:"name"`
}

// FridgeState is the signed-in user's current fridge: the saved ingredients and
// the photos from their latest scans.
type FridgeState struct {
	Items  []PantryItem `json:"items"`
	Photos []PostImage  `json:"photos"`
}
