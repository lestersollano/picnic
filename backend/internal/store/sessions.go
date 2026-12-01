package store

import (
	"context"
	"database/sql"
	"time"

	"github.com/google/uuid"

	"picnic/backend/internal/models"
)

// CreateSession persists only the SHA-256 token hash.
func (s *Store) CreateSession(ctx context.Context, userID uuid.UUID, tokenHash string, expiresAt time.Time) (uuid.UUID, error) {
	var id uuid.UUID
	err := s.pool.QueryRow(ctx, `
		INSERT INTO sessions (user_id, token_hash, expires_at)
		VALUES ($1, $2, $3)
		RETURNING id
	`, userID, tokenHash, expiresAt).Scan(&id)
	return id, err
}

// SessionUser resolves a token hash to its live session and user.
func (s *Store) SessionUser(ctx context.Context, tokenHash string) (*models.User, uuid.UUID, error) {
	var sessionID uuid.UUID
	var user models.User
	var avatar sql.NullString
	err := s.pool.QueryRow(ctx, `
		SELECT s.id,
		       u.id, u.username, u.email, u.password_hash, u.display_name,
		       u.avatar_url, u.role, u.created_at, u.updated_at
		FROM sessions s
		JOIN users u ON u.id = s.user_id
		WHERE s.token_hash = $1
		  AND s.revoked_at IS NULL
		  AND s.expires_at > now()
	`, tokenHash).Scan(
		&sessionID,
		&user.ID, &user.Username, &user.Email, &user.PasswordHash,
		&user.DisplayName, &avatar, &user.Role, &user.CreatedAt, &user.UpdatedAt,
	)
	if err != nil {
		return nil, uuid.Nil, err
	}
	user.AvatarURL = nullString(avatar)
	return &user, sessionID, nil
}

// TouchSession updates last_used_at at most once every five minutes.
func (s *Store) TouchSession(ctx context.Context, sessionID uuid.UUID) {
	_, _ = s.pool.Exec(ctx, `
		UPDATE sessions SET last_used_at = now()
		WHERE id = $1 AND last_used_at < now() - interval '5 minutes'
	`, sessionID)
}

func (s *Store) RevokeSession(ctx context.Context, sessionID uuid.UUID) error {
	_, err := s.pool.Exec(ctx, `
		UPDATE sessions SET revoked_at = now()
		WHERE id = $1 AND revoked_at IS NULL
	`, sessionID)
	return err
}
