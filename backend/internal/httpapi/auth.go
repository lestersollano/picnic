package httpapi

import (
	"errors"
	"net/http"
	"net/mail"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/auth"
	"picnic/backend/internal/models"
)

const (
	ctxUserKey    = "picnic.user"
	ctxSessionKey = "picnic.session"
	ctxTokenKey   = "picnic.token_hash"
)

func (s *Server) optionalAuth() gin.HandlerFunc {
	return func(c *gin.Context) {
		token := bearerToken(c)
		if token == "" {
			c.Next()
			return
		}
		s.attachSession(c, token, false)
		c.Next()
	}
}

func (s *Server) requireAuth() gin.HandlerFunc {
	return func(c *gin.Context) {
		token := bearerToken(c)
		if token == "" {
			fail(c, http.StatusUnauthorized, "unauthorized", "Sign in to continue.")
			return
		}
		if !s.attachSession(c, token, true) {
			return
		}
		c.Next()
	}
}

func (s *Server) attachSession(c *gin.Context, token string, required bool) bool {
	user, sessionID, err := s.store.SessionUser(c.Request.Context(), auth.HashToken(token))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			if required {
				fail(c, http.StatusUnauthorized, "invalid_session", "Your session has expired. Sign in again.")
			}
			return false
		}
		fail(c, http.StatusInternalServerError, "session_error", "Could not verify your session.")
		return false
	}
	c.Set(ctxUserKey, user)
	c.Set(ctxSessionKey, sessionID)
	c.Set(ctxTokenKey, auth.HashToken(token))
	s.store.TouchSession(c.Request.Context(), sessionID)
	return true
}

func (s *Server) requireAdmin() gin.HandlerFunc {
	return func(c *gin.Context) {
		user, ok := currentUser(c)
		if !ok {
			fail(c, http.StatusUnauthorized, "unauthorized", "Sign in to continue.")
			return
		}
		if user.Role != "admin" {
			fail(c, http.StatusForbidden, "forbidden", "Administrator access is required.")
			return
		}
		c.Next()
	}
}

func currentUser(c *gin.Context) (*models.User, bool) {
	value, exists := c.Get(ctxUserKey)
	if !exists {
		return nil, false
	}
	user, ok := value.(*models.User)
	return user, ok
}

func bearerToken(c *gin.Context) string {
	header := strings.TrimSpace(c.GetHeader("Authorization"))
	if len(header) < 7 || !strings.EqualFold(header[:7], "Bearer ") {
		return ""
	}
	return strings.TrimSpace(header[7:])
}

type registerRequest struct {
	Username    string  `json:"username"`
	Email       string  `json:"email"`
	Password    string  `json:"password"`
	DisplayName string  `json:"displayName"`
	AvatarURL   *string `json:"avatarUrl"`
}

type loginRequest struct {
	Identifier string `json:"identifier"`
	Email      string `json:"email"`
	Password   string `json:"password"`
}

type sessionResponse struct {
	Token     string       `json:"token"`
	ExpiresAt time.Time    `json:"expiresAt"`
	User      *models.User `json:"user"`
}

func (s *Server) register(c *gin.Context) {
	var request registerRequest
	if !bindJSON(c, &request) {
		return
	}
	username := auth.NormalizeUsername(request.Username)
	if !auth.ValidUsername(username) {
		fail(c, http.StatusUnprocessableEntity, "invalid_username", "Username must be 3-30 characters using letters, numbers, dots or underscores.")
		return
	}
	email := auth.NormalizeEmail(request.Email)
	address, err := mail.ParseAddress(email)
	if err != nil || !strings.EqualFold(address.Address, email) {
		fail(c, http.StatusUnprocessableEntity, "invalid_email", "Enter a valid email address.")
		return
	}
	hash, err := auth.HashPassword(request.Password)
	if err != nil {
		fail(c, http.StatusUnprocessableEntity, "invalid_password", err.Error())
		return
	}
	displayName := strings.TrimSpace(request.DisplayName)
	if displayName == "" {
		displayName = username
	}
	if len([]rune(displayName)) > 80 {
		fail(c, http.StatusUnprocessableEntity, "invalid_display_name", "Display name must be at most 80 characters.")
		return
	}
	user, err := s.store.CreateUser(c.Request.Context(), username, email, hash, displayName, request.AvatarURL, "user")
	if err != nil {
		switch s.store.UniqueConstraintName(err) {
		case "users_username_key":
			fail(c, http.StatusConflict, "username_taken", "That username is already taken.")
		case "users_email_key":
			fail(c, http.StatusConflict, "email_taken", "An account with that email already exists.")
		default:
			fail(c, http.StatusInternalServerError, "create_user_failed", "Could not create your account.")
		}
		return
	}
	s.issueSession(c, user, http.StatusCreated)
}

func (s *Server) login(c *gin.Context) {
	var request loginRequest
	if !bindJSON(c, &request) {
		return
	}
	identifier := strings.TrimSpace(request.Identifier)
	if identifier == "" {
		identifier = strings.TrimSpace(request.Email)
	}
	if identifier == "" || request.Password == "" {
		fail(c, http.StatusUnprocessableEntity, "missing_credentials", "Enter your email or username and password.")
		return
	}
	user, err := s.store.GetUserByIdentifier(c.Request.Context(), identifier)
	if err != nil || !auth.CheckPassword(user.PasswordHash, request.Password) {
		fail(c, http.StatusUnauthorized, "invalid_credentials", "The email or password is incorrect.")
		return
	}
	s.issueSession(c, user, http.StatusOK)
}

func (s *Server) issueSession(c *gin.Context, user *models.User, status int) {
	token, err := auth.NewSessionToken()
	if err != nil {
		fail(c, http.StatusInternalServerError, "session_failed", "Could not create a session.")
		return
	}
	expiresAt := time.Now().Add(s.cfg.SessionTTL)
	if _, err := s.store.CreateSession(c.Request.Context(), user.ID, auth.HashToken(token), expiresAt); err != nil {
		fail(c, http.StatusInternalServerError, "session_failed", "Could not create a session.")
		return
	}
	s.resolveUser(c, user)
	c.JSON(status, sessionResponse{Token: token, ExpiresAt: expiresAt, User: user})
}

func (s *Server) logout(c *gin.Context) {
	value, exists := c.Get(ctxSessionKey)
	if !exists {
		c.Status(http.StatusNoContent)
		return
	}
	sessionID, ok := value.(uuid.UUID)
	if !ok {
		c.Status(http.StatusNoContent)
		return
	}
	if err := s.store.RevokeSession(c.Request.Context(), sessionID); err != nil {
		fail(c, http.StatusInternalServerError, "logout_failed", "Could not end your session.")
		return
	}
	c.Status(http.StatusNoContent)
}

func (s *Server) me(c *gin.Context) {
	user, _ := currentUser(c)
	s.resolveUser(c, user)
	c.JSON(http.StatusOK, gin.H{"user": user})
}

// completeOnboarding remembers that this account has seen the in-app welcome
// tour. It is separate from the profile update so an offline or older client
// never has to send profile fields just to dismiss the tour.
func (s *Server) completeOnboarding(c *gin.Context) {
	user, _ := currentUser(c)
	updated, err := s.store.CompleteOnboarding(c.Request.Context(), user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "onboarding_failed", "Could not save your welcome tour.")
		return
	}
	s.resolveUser(c, updated)
	c.JSON(http.StatusOK, gin.H{"user": updated})
}

type updateMeRequest struct {
	DisplayName *string `json:"displayName"`
	Username    *string `json:"username"`
	AvatarURL   *string `json:"avatarUrl"`
	ClearAvatar *bool   `json:"clearAvatar"`
}

func (s *Server) updateMe(c *gin.Context) {
	user, _ := currentUser(c)
	var request updateMeRequest
	if !bindJSON(c, &request) {
		return
	}
	var displayName, username *string
	if request.DisplayName != nil {
		value := strings.TrimSpace(*request.DisplayName)
		if value == "" || len([]rune(value)) > 80 {
			fail(c, http.StatusUnprocessableEntity, "invalid_display_name", "Display name must be 1-80 characters.")
			return
		}
		displayName = &value
	}
	if request.Username != nil {
		value := auth.NormalizeUsername(*request.Username)
		if !auth.ValidUsername(value) {
			fail(c, http.StatusUnprocessableEntity, "invalid_username", "Username must be 3-30 characters using letters, numbers, dots or underscores.")
			return
		}
		username = &value
	}
	var avatarURL *string
	if request.AvatarURL != nil {
		value := strings.TrimSpace(*request.AvatarURL)
		if value != "" && !strings.HasPrefix(value, "http://") && !strings.HasPrefix(value, "https://") && !strings.HasPrefix(value, "s3://") {
			fail(c, http.StatusUnprocessableEntity, "invalid_avatar", "Avatar must be an HTTP(S) or uploaded image reference.")
			return
		}
		if value == "" {
			avatarURL = nil
		} else {
			avatarURL = &value
		}
	}
	clearAvatar := (request.ClearAvatar != nil && *request.ClearAvatar) || (request.AvatarURL != nil && strings.TrimSpace(*request.AvatarURL) == "")
	updated, err := s.store.UpdateUser(c.Request.Context(), user.ID, displayName, username, avatarURL, clearAvatar)
	if err != nil {
		switch s.store.UniqueConstraintName(err) {
		case "users_username_key":
			fail(c, http.StatusConflict, "username_taken", "That username is already taken.")
		default:
			fail(c, http.StatusInternalServerError, "update_failed", "Could not update your profile.")
		}
		return
	}
	s.resolveUser(c, updated)
	c.JSON(http.StatusOK, gin.H{"user": updated})
}
