package httpapi

import (
	"errors"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/models"
)

func (s *Server) viewerID(c *gin.Context) uuid.UUID {
	if user, ok := currentUser(c); ok {
		return user.ID
	}
	return uuid.Nil
}

func (s *Server) listFeed(c *gin.Context) {
	limit, offset := pageParams(c)
	author := strings.TrimPrefix(strings.TrimSpace(c.Query("author")), "@")
	posts, err := s.store.ListPosts(c.Request.Context(), s.viewerID(c), author, limit, offset)
	if err != nil {
		fail(c, http.StatusInternalServerError, "feed_failed", "Could not load the feed.")
		return
	}
	s.resolvePosts(c, posts)
	c.JSON(http.StatusOK, gin.H{"posts": posts, "limit": limit, "offset": offset})
}

func (s *Server) getPost(c *gin.Context) {
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	post, err := s.store.GetPost(c.Request.Context(), id, s.viewerID(c))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "post_not_found", "That post no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "post_failed", "Could not load that post.")
		return
	}
	if post.IsRemovedByAdmin {
		if user, ok := currentUser(c); !ok || (post.Author.ID != user.ID && user.Role != "admin") {
			fail(c, http.StatusNotFound, "post_not_found", "That post no longer exists.")
			return
		}
	}
	s.resolvePost(c, post)
	c.JSON(http.StatusOK, gin.H{"post": post})
}

type createPostRequest struct {
	RecipeID  uuid.UUID `json:"recipeId"`
	Caption   *string   `json:"caption"`
	ImageKeys []string  `json:"imageKeys"`
	ImageURLs []string  `json:"imageUrls"`
}

func (s *Server) createPost(c *gin.Context) {
	user, _ := currentUser(c)
	var request createPostRequest
	if !bindJSON(c, &request) {
		return
	}
	if request.RecipeID == uuid.Nil {
		fail(c, http.StatusUnprocessableEntity, "missing_recipe", "Choose a recipe for this post.")
		return
	}
	exists, err := s.store.CanAccessRecipe(c.Request.Context(), request.RecipeID, user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "post_failed", "Could not check that recipe.")
		return
	}
	if !exists {
		fail(c, http.StatusNotFound, "recipe_not_found", "That recipe does not exist or is private.")
		return
	}

	refs := make([]string, 0, len(request.ImageKeys)+len(request.ImageURLs))
	for _, ref := range append(append([]string{}, request.ImageKeys...), request.ImageURLs...) {
		ref = strings.TrimSpace(ref)
		if ref == "" {
			continue
		}
		if len([]rune(ref)) > 2048 {
			fail(c, http.StatusUnprocessableEntity, "invalid_image", "One of the image references is too long.")
			return
		}
		if !strings.HasPrefix(ref, "s3://") && !strings.HasPrefix(ref, "http://") && !strings.HasPrefix(ref, "https://") {
			fail(c, http.StatusUnprocessableEntity, "invalid_image", "Images must be uploads or HTTP(S) URLs.")
			return
		}
		refs = append(refs, ref)
	}
	if len(refs) > 6 {
		fail(c, http.StatusUnprocessableEntity, "too_many_images", "A post can have at most 6 images.")
		return
	}

	var caption *string
	if request.Caption != nil {
		value := strings.TrimSpace(*request.Caption)
		if len([]rune(value)) > 2200 {
			fail(c, http.StatusUnprocessableEntity, "caption_too_long", "Caption must be at most 2200 characters.")
			return
		}
		if value != "" {
			caption = &value
		}
	}

	post, err := s.store.CreatePost(c.Request.Context(), user.ID, request.RecipeID, caption, refs)
	if err != nil {
		fail(c, http.StatusInternalServerError, "post_failed", "Could not publish your post.")
		return
	}
	s.resolvePost(c, post)
	c.JSON(http.StatusCreated, gin.H{"post": post})
}

func (s *Server) deletePost(c *gin.Context) {
	user, _ := currentUser(c)
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	post, err := s.store.GetPost(c.Request.Context(), id, user.ID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "post_not_found", "That post no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "post_failed", "Could not load that post.")
		return
	}
	if post.Author.ID != user.ID && user.Role != "admin" {
		fail(c, http.StatusForbidden, "forbidden", "You can only delete your own posts.")
		return
	}
	if err := s.store.DeletePost(c.Request.Context(), id); err != nil {
		fail(c, http.StatusInternalServerError, "delete_failed", "Could not delete that post.")
		return
	}
	c.Status(http.StatusNoContent)
}

func (s *Server) likePost(c *gin.Context) {
	user, _ := currentUser(c)
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	count, err := s.store.LikePost(c.Request.Context(), user.ID, id)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "post_not_found", "That post no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "like_failed", "Could not like that post.")
		return
	}
	c.JSON(http.StatusOK, gin.H{"liked": true, "likeCount": count})
}

func (s *Server) unlikePost(c *gin.Context) {
	user, _ := currentUser(c)
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	count, err := s.store.UnlikePost(c.Request.Context(), user.ID, id)
	if err != nil {
		fail(c, http.StatusInternalServerError, "unlike_failed", "Could not unlike that post.")
		return
	}
	c.JSON(http.StatusOK, gin.H{"liked": false, "likeCount": count})
}

type reportRequest struct {
	Reason string `json:"reason"`
}

func (s *Server) reportPost(c *gin.Context) {
	user, _ := currentUser(c)
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	var request reportRequest
	if !bindJSON(c, &request) {
		return
	}
	reason := strings.TrimSpace(request.Reason)
	if len([]rune(reason)) < 3 || len([]rune(reason)) > 1000 {
		fail(c, http.StatusUnprocessableEntity, "invalid_reason", "Report reason must be 3-1000 characters.")
		return
	}
	if _, err := s.store.GetPost(c.Request.Context(), id, user.ID); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "post_not_found", "That post no longer exists.")
			return
		}
		fail(c, http.StatusInternalServerError, "report_failed", "Could not report that post.")
		return
	}
	report, err := s.store.ReportPost(c.Request.Context(), user.ID, id, reason)
	if err != nil {
		fail(c, http.StatusInternalServerError, "report_failed", "Could not report that post.")
		return
	}
	c.JSON(http.StatusCreated, gin.H{"report": report})
}

func (s *Server) resolvePost(c *gin.Context, post *models.Post) {
	if post == nil {
		return
	}
	post.Recipe.ImageURL = s.resolveImage(c, post.Recipe.ImageURL)
	for j := range post.Images {
		post.Images[j].ImageURL = s.resolveImage(c, post.Images[j].ImageURL)
	}
	s.resolveUserSummary(c, &post.Author)
}

func (s *Server) resolvePosts(c *gin.Context, posts []models.Post) {
	for i := range posts {
		s.resolvePost(c, &posts[i])
	}
}
