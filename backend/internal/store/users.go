package store

import (
	"context"
	"database/sql"
	"fmt"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/models"
)

const userColumns = `id, username, email, password_hash, display_name, avatar_url, role, is_done_onboarding, created_at, updated_at`

func scanUser(row pgx.Row) (*models.User, error) {
	var user models.User
	var avatar sql.NullString
	err := row.Scan(
		&user.ID, &user.Username, &user.Email, &user.PasswordHash,
		&user.DisplayName, &avatar, &user.Role, &user.IsDoneOnboarding,
		&user.CreatedAt, &user.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	user.AvatarURL = nullString(avatar)
	return &user, nil
}

// CreateUser inserts a new account and returns the persisted row.
func (s *Store) CreateUser(ctx context.Context, username, email, passwordHash, displayName string, avatarURL *string, role string) (*models.User, error) {
	if role == "" {
		role = "user"
	}
	row := s.pool.QueryRow(ctx, `
		INSERT INTO users (username, email, password_hash, display_name, avatar_url, role)
		VALUES ($1, $2, $3, $4, $5, $6)
		RETURNING `+userColumns,
		username, email, passwordHash, displayName, avatarURL, role,
	)
	return scanUser(row)
}

// GetUserByID returns an account, or pgx.ErrNoRows.
func (s *Store) GetUserByID(ctx context.Context, id uuid.UUID) (*models.User, error) {
	row := s.pool.QueryRow(ctx, `SELECT `+userColumns+` FROM users WHERE id = $1`, id)
	return scanUser(row)
}

// GetUserByIdentifier accepts either an email or a username (leading @ allowed).
func (s *Store) GetUserByIdentifier(ctx context.Context, identifier string) (*models.User, error) {
	identifier = strings.TrimPrefix(strings.TrimSpace(identifier), "@")
	row := s.pool.QueryRow(ctx, `
		SELECT `+userColumns+`
		FROM users
		WHERE lower(username) = lower($1) OR lower(email) = lower($1)
		LIMIT 1
	`, identifier)
	return scanUser(row)
}

// UpdateUser changes only the fields supplied. clearAvatar sets avatar_url to
// NULL; avatarURL sets a new value.
func (s *Store) UpdateUser(ctx context.Context, id uuid.UUID, displayName, username *string, avatarURL *string, clearAvatar bool) (*models.User, error) {
	sets := []string{"updated_at = now()"}
	args := []any{id}
	add := func(column string, value any) {
		args = append(args, value)
		sets = append(sets, fmt.Sprintf("%s = $%d", column, len(args)))
	}
	if displayName != nil {
		add("display_name", *displayName)
	}
	if username != nil {
		add("username", *username)
	}
	if avatarURL != nil {
		add("avatar_url", *avatarURL)
	} else if clearAvatar {
		sets = append(sets, "avatar_url = NULL")
	}

	query := `UPDATE users SET ` + strings.Join(sets, ", ") + ` WHERE id = $1 RETURNING ` + userColumns
	row := s.pool.QueryRow(ctx, query, args...)
	return scanUser(row)
}

// CompleteOnboarding marks the account's in-app onboarding as finished.
func (s *Store) CompleteOnboarding(ctx context.Context, id uuid.UUID) (*models.User, error) {
	row := s.pool.QueryRow(ctx, `
		UPDATE users SET is_done_onboarding = true, updated_at = now()
		WHERE id = $1
		RETURNING `+userColumns, id)
	return scanUser(row)
}

// ListUsers returns every account. Admins come first, then each group is
// ordered by display name so the roles screen reads predictably.
func (s *Store) ListUsers(ctx context.Context) ([]models.User, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT `+userColumns+`
		FROM users
		ORDER BY (role = 'admin') DESC, lower(display_name), lower(username)
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	users := make([]models.User, 0)
	for rows.Next() {
		user, err := scanUser(rows)
		if err != nil {
			return nil, err
		}
		users = append(users, *user)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return users, nil
}

// UpdateUserRole promotes or demotes an account and returns the updated row.
func (s *Store) UpdateUserRole(ctx context.Context, id uuid.UUID, role string) (*models.User, error) {
	row := s.pool.QueryRow(ctx, `
		UPDATE users SET role = $2, updated_at = now()
		WHERE id = $1
		RETURNING `+userColumns, id, role)
	return scanUser(row)
}

// EnsureUserExists is used by the seeder for fixed demo identities.
func (s *Store) FindUserByUsername(ctx context.Context, username string) (*models.User, error) {
	row := s.pool.QueryRow(ctx, `SELECT `+userColumns+` FROM users WHERE lower(username) = lower($1)`, username)
	return scanUser(row)
}

// SetUserRole is an administrative helper used by the seeder.
func (s *Store) SetUserRole(ctx context.Context, id uuid.UUID, role string) error {
	_, err := s.pool.Exec(ctx, `UPDATE users SET role = $2, updated_at = now() WHERE id = $1`, id, role)
	return err
}
