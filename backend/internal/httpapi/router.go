package httpapi

import (
	"net/http"
	"strings"
	"time"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"

	"picnic/backend/internal/config"
	"picnic/backend/internal/models"
	"picnic/backend/internal/services"
	"picnic/backend/internal/storage"
	"picnic/backend/internal/store"
)

// Server wires configuration, persistence and external services into Gin.
type Server struct {
	cfg         *config.Config
	store       *store.Store
	detector    services.Detector
	generator   services.RecipeGenerator
	imageFinder services.RecipeImageFinder
	imageClient *http.Client
	storage     *storage.S3
}

func New(cfg *config.Config, st *store.Store, detector services.Detector, generator services.RecipeGenerator, imageFinder services.RecipeImageFinder, objectStorage *storage.S3) *Server {
	return &Server{
		cfg:         cfg,
		store:       st,
		detector:    detector,
		generator:   generator,
		imageFinder: imageFinder,
		imageClient: &http.Client{Timeout: 10 * time.Second},
		storage:     objectStorage,
	}
}

func (s *Server) Router() *gin.Engine {
	if s.cfg.Env == "production" {
		gin.SetMode(gin.ReleaseMode)
	}
	router := gin.New()
	router.Use(gin.Logger(), gin.Recovery())
	_ = router.SetTrustedProxies(nil)

	corsConfig := cors.Config{
		AllowMethods:     []string{http.MethodGet, http.MethodPost, http.MethodPatch, http.MethodPut, http.MethodDelete, http.MethodOptions},
		AllowHeaders:     []string{"Authorization", "Content-Type", "Accept", "X-Requested-With"},
		ExposeHeaders:    []string{"Content-Length"},
		AllowCredentials: false,
		MaxAge:           12 * time.Hour,
	}
	if len(s.cfg.CORSOrigins) == 1 && s.cfg.CORSOrigins[0] == "*" {
		corsConfig.AllowAllOrigins = true
	} else {
		corsConfig.AllowOrigins = s.cfg.CORSOrigins
	}
	router.Use(cors.New(corsConfig))

	router.GET("/healthz", s.health)

	v1 := router.Group("/api/v1")
	{
		auth := v1.Group("/auth")
		{
			auth.POST("/register", s.register)
			auth.POST("/login", s.login)
			auth.POST("/logout", s.requireAuth(), s.logout)
			auth.GET("/me", s.requireAuth(), s.me)
		}

		v1.PATCH("/users/me", s.requireAuth(), s.updateMe)
		v1.POST("/users/me/onboarding", s.requireAuth(), s.completeOnboarding)

		v1.GET("/feed", s.optionalAuth(), s.listFeed)
		v1.POST("/posts", s.requireAuth(), s.createPost)
		v1.GET("/posts/:id", s.optionalAuth(), s.getPost)
		v1.DELETE("/posts/:id", s.requireAuth(), s.deletePost)
		v1.POST("/posts/:id/like", s.requireAuth(), s.likePost)
		v1.DELETE("/posts/:id/like", s.requireAuth(), s.unlikePost)
		v1.POST("/posts/:id/report", s.requireAuth(), s.reportPost)

		v1.GET("/recipes", s.optionalAuth(), s.listRecipes)
		v1.GET("/recipes/:id", s.optionalAuth(), s.getRecipe)
		v1.DELETE("/recipes/:id", s.requireAuth(), s.deleteRecipe)
		v1.POST("/recipes", s.requireAuth(), s.createRecipe)
		v1.POST("/recipes/suggest", s.requireAuth(), s.suggestRecipes)
		v1.POST("/recipes/suggest/more", s.requireAuth(), s.suggestMoreRecipes)

		v1.GET("/me/items", s.requireAuth(), s.getPantry)
		v1.PUT("/me/items", s.requireAuth(), s.replacePantry)
		v1.GET("/me/fridge", s.requireAuth(), s.getFridge)

		v1.POST("/uploads", s.requireAuth(), s.uploadImage)
		v1.POST("/fridge/scan", s.requireAuth(), s.scanFridge)

		admin := v1.Group("/admin", s.requireAuth(), s.requireAdmin())
		{
			admin.GET("/users", s.listUsers)
			admin.PATCH("/users/:id/role", s.updateUserRole)
			admin.GET("/reports", s.listReports)
			admin.PATCH("/reports/:id", s.updateReport)
			admin.PATCH("/posts/:id", s.moderatePost)
		}
	}

	router.NoRoute(func(c *gin.Context) {
		fail(c, http.StatusNotFound, "not_found", "The requested route does not exist.")
	})
	return router
}

func (s *Server) health(c *gin.Context) {
	c.JSON(http.StatusOK, gin.H{
		"status":   "ok",
		"deepseek": s.cfg.DeepSeekConfigured(),
		"serper":   s.cfg.SerperConfigured(),
		"storage":  s.storage != nil,
	})
}

func (s *Server) resolveImage(c *gin.Context, ref string) string {
	if ref == "" || s.storage == nil {
		return ref
	}
	return s.storage.Resolve(c.Request.Context(), ref)
}

// resolveAvatar turns a stored avatar reference into a URL the app can load.
// Uploaded avatars are kept as s3:// references so presigned links can be
// regenerated on every response instead of expiring in the database.
func (s *Server) resolveAvatar(c *gin.Context, ref *string) *string {
	if ref == nil || strings.TrimSpace(*ref) == "" {
		return ref
	}
	resolved := s.resolveImage(c, *ref)
	return &resolved
}

func (s *Server) resolveUser(c *gin.Context, user *models.User) {
	if user == nil {
		return
	}
	user.AvatarURL = s.resolveAvatar(c, user.AvatarURL)
}

func (s *Server) resolveUserSummary(c *gin.Context, user *models.UserSummary) {
	if user == nil {
		return
	}
	user.AvatarURL = s.resolveAvatar(c, user.AvatarURL)
}

func (s *Server) resolveImages(c *gin.Context, refs []string) []string {
	out := make([]string, len(refs))
	for i, ref := range refs {
		out[i] = s.resolveImage(c, ref)
	}
	return out
}
