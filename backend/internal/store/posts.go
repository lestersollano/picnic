package store

import (
	"context"
	"database/sql"
	"errors"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"picnic/backend/internal/models"
)

const postSelect = `
	SELECT p.id, p.caption, p.created_at, p.updated_at,
	       u.id, u.username, u.display_name, u.avatar_url,
	       r.id, r.title, r.image_url, r.kcal, r.grams_protein, r.grams_fat,
	       r.difficulty, r.serving, r.estimated_time_minutes,
	       (SELECT count(*) FROM post_likes pl WHERE pl.post_id = p.id) AS like_count,
	       EXISTS(SELECT 1 FROM post_likes pl WHERE pl.post_id = p.id AND pl.user_id = $1) AS liked_by_me,
	       (p.author_id = $1) AS is_mine,
	       p.is_removed_by_admin
	FROM posts p
	JOIN users u ON u.id = p.author_id
	JOIN recipes r ON r.id = p.recipe_id
`

func scanPost(row pgx.Row) (*models.Post, error) {
	var post models.Post
	var caption, avatar sql.NullString
	err := row.Scan(
		&post.ID, &caption, &post.CreatedAt, &post.UpdatedAt,
		&post.Author.ID, &post.Author.Username, &post.Author.DisplayName, &avatar,
		&post.Recipe.ID, &post.Recipe.Title, &post.Recipe.ImageURL,
		&post.Recipe.Kcal, &post.Recipe.ProteinGrams, &post.Recipe.FatGrams,
		&post.Recipe.Difficulty, &post.Recipe.Serving, &post.Recipe.EstimatedTimeMinutes,
		&post.LikeCount, &post.LikedByMe, &post.IsMine, &post.IsRemovedByAdmin,
	)
	if err != nil {
		return nil, err
	}
	if caption.Valid {
		post.Caption = &caption.String
	}
	post.Author.AvatarURL = nullString(avatar)
	post.Images = []models.PostImage{}
	return &post, nil
}

// ListPosts returns the community feed newest-first. Posts removed by an admin
// are hidden from everyone except their author, who can still see and delete
// their own post. When author is non-empty, only that username's posts are
// returned (used by the account page to show every post it has published).
func (s *Store) ListPosts(ctx context.Context, viewerID uuid.UUID, author string, limit, offset int) ([]models.Post, error) {
	rows, err := s.pool.Query(ctx, postSelect+`
		WHERE (NOT p.is_removed_by_admin OR p.author_id = $1)
		  AND ($4 = '' OR lower(u.username) = lower($4))
		ORDER BY p.created_at DESC, p.id DESC
		LIMIT $2 OFFSET $3
	`, viewerID, limit, offset, author)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]models.Post, 0)
	for rows.Next() {
		post, err := scanPost(rows)
		if err != nil {
			return nil, err
		}
		posts = append(posts, *post)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if err := s.loadPostImages(ctx, posts); err != nil {
		return nil, err
	}
	return posts, nil
}

// GetPost returns a single post, or pgx.ErrNoRows.
func (s *Store) GetPost(ctx context.Context, id, viewerID uuid.UUID) (*models.Post, error) {
	row := s.pool.QueryRow(ctx, postSelect+` WHERE p.id = $2`, viewerID, id)
	post, err := scanPost(row)
	if err != nil {
		return nil, err
	}
	list := []models.Post{*post}
	if err := s.loadPostImages(ctx, list); err != nil {
		return nil, err
	}
	return &list[0], nil
}

func (s *Store) loadPostImages(ctx context.Context, posts []models.Post) error {
	if len(posts) == 0 {
		return nil
	}
	ids := make([]uuid.UUID, 0, len(posts))
	index := make(map[uuid.UUID]int, len(posts))
	for i := range posts {
		ids = append(ids, posts[i].ID)
		index[posts[i].ID] = i
	}
	rows, err := s.pool.Query(ctx, `
		SELECT id, post_id, image_url, sequence
		FROM post_images
		WHERE post_id = ANY($1)
		ORDER BY sequence, id
	`, ids)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var postID uuid.UUID
		var image models.PostImage
		if err := rows.Scan(&image.ID, &postID, &image.ImageURL, &image.Sequence); err != nil {
			return err
		}
		i := index[postID]
		posts[i].Images = append(posts[i].Images, image)
	}
	return rows.Err()
}

// CreatePost inserts a post and its images in one transaction.
func (s *Store) CreatePost(ctx context.Context, authorID, recipeID uuid.UUID, caption *string, imageRefs []string) (*models.Post, error) {
	var postID uuid.UUID
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `
			INSERT INTO posts (author_id, recipe_id, caption, created_at, updated_at)
			VALUES ($1, $2, $3, now(), now())
			RETURNING id
		`, authorID, recipeID, caption).Scan(&postID)
		if err != nil {
			return err
		}
		for i, ref := range imageRefs {
			if _, err := tx.Exec(ctx, `
				INSERT INTO post_images (image_url, post_id, sequence) VALUES ($1, $2, $3)
			`, ref, postID, i); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetPost(ctx, postID, authorID)
}

// DeletePost removes a post. Ownership is enforced by the caller.
func (s *Store) DeletePost(ctx context.Context, id uuid.UUID) error {
	tag, err := s.pool.Exec(ctx, `DELETE FROM posts WHERE id = $1`, id)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return pgx.ErrNoRows
	}
	return nil
}

// ResolveReportsForPost marks every open report on a post as resolved. It is
// used when an admin keeps a post after reviewing its reports.
func (s *Store) ResolveReportsForPost(ctx context.Context, postID uuid.UUID) (int, error) {
	var resolved int
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		var locked uuid.UUID
		if err := tx.QueryRow(ctx, `SELECT id FROM posts WHERE id = $1 FOR UPDATE`, postID).Scan(&locked); err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `
			UPDATE post_reports
			SET status = 'resolved', updated_at = now()
			WHERE post_id = $1 AND status <> 'resolved'
		`, postID)
		if err != nil {
			return err
		}
		resolved = int(tag.RowsAffected())
		return nil
	})
	return resolved, err
}

// RemovePostByAdmin hides a post from public feeds without deleting it and
// closes every open report on it. The author keeps access so they can see why
// the post disappeared and delete it themselves.
func (s *Store) RemovePostByAdmin(ctx context.Context, postID uuid.UUID) (int, error) {
	var resolved int
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `
			UPDATE posts
			SET is_removed_by_admin = true, updated_at = now()
			WHERE id = $1
		`, postID)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return pgx.ErrNoRows
		}
		tag, err = tx.Exec(ctx, `
			UPDATE post_reports
			SET status = 'resolved', updated_at = now()
			WHERE post_id = $1 AND status <> 'resolved'
		`, postID)
		if err != nil {
			return err
		}
		resolved = int(tag.RowsAffected())
		return nil
	})
	return resolved, err
}

// LikePost is idempotent. It serializes concurrent likes on the same post with
// a row lock because 001.sql has no unique constraint on (user_id, post_id).
func (s *Store) LikePost(ctx context.Context, userID, postID uuid.UUID) (int, error) {
	var count int
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		var locked uuid.UUID
		if err := tx.QueryRow(ctx, `SELECT id FROM posts WHERE id = $1 FOR UPDATE`, postID).Scan(&locked); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `
			INSERT INTO post_likes (user_id, post_id, created_at)
			SELECT $1, $2, now()
			WHERE NOT EXISTS (
				SELECT 1 FROM post_likes WHERE user_id = $1 AND post_id = $2
			)
		`, userID, postID); err != nil {
			return err
		}
		return tx.QueryRow(ctx, `SELECT count(*) FROM post_likes WHERE post_id = $1`, postID).Scan(&count)
	})
	return count, err
}

// UnlikePost is idempotent.
func (s *Store) UnlikePost(ctx context.Context, userID, postID uuid.UUID) (int, error) {
	var count int
	err := s.WithTx(ctx, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `DELETE FROM post_likes WHERE user_id = $1 AND post_id = $2`, userID, postID); err != nil {
			return err
		}
		return tx.QueryRow(ctx, `SELECT count(*) FROM post_likes WHERE post_id = $1`, postID).Scan(&count)
	})
	return count, err
}

// ReportPost stores a pending report. Duplicate reports are allowed by 001.sql.
func (s *Store) ReportPost(ctx context.Context, reporterID, postID uuid.UUID, reason string) (*models.PostReport, error) {
	var report models.PostReport
	err := s.pool.QueryRow(ctx, `
		INSERT INTO post_reports (post_id, reason, reporter_id, created_at, updated_at, status)
		VALUES ($1, $2, $3, now(), now(), 'pending')
		RETURNING id, post_id, reason, reporter_id, status, created_at, updated_at
	`, postID, reason, reporterID).Scan(
		&report.ID, &report.PostID, &report.Reason, &report.ReporterID,
		&report.Status, &report.CreatedAt, &report.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &report, nil
}

// ListReports returns newest reports with reporter details. Post details are
// loaded separately so the admin response is self-contained.
func (s *Store) ListReports(ctx context.Context, status string) ([]models.PostReport, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT pr.id, pr.post_id, pr.reason, pr.reporter_id, pr.status,
		       pr.created_at, pr.updated_at,
		       u.id, u.username, u.display_name, u.avatar_url
		FROM post_reports pr
		JOIN users u ON u.id = pr.reporter_id
		WHERE $1 = '' OR pr.status::text = $1
		ORDER BY pr.created_at DESC
	`, status)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	reports := make([]models.PostReport, 0)
	for rows.Next() {
		var report models.PostReport
		var avatar sql.NullString
		if err := rows.Scan(
			&report.ID, &report.PostID, &report.Reason, &report.ReporterID,
			&report.Status, &report.CreatedAt, &report.UpdatedAt,
			&report.Reporter.ID, &report.Reporter.Username,
			&report.Reporter.DisplayName, &avatar,
		); err != nil {
			return nil, err
		}
		report.Reporter.AvatarURL = nullString(avatar)
		reports = append(reports, report)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	for i := range reports {
		post, err := s.GetPost(ctx, reports[i].PostID, uuid.Nil)
		if err == nil {
			reports[i].Post = post
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return nil, err
		}
	}
	return reports, nil
}

func (s *Store) UpdateReportStatus(ctx context.Context, id uuid.UUID, status string) (*models.PostReport, error) {
	var report models.PostReport
	var avatar sql.NullString
	err := s.pool.QueryRow(ctx, `
		WITH updated AS (
			UPDATE post_reports
			SET status = $2, updated_at = now()
			WHERE id = $1
			RETURNING id, post_id, reason, reporter_id, status, created_at, updated_at
		)
		SELECT up.id, up.post_id, up.reason, up.reporter_id, up.status,
		       up.created_at, up.updated_at,
		       u.id, u.username, u.display_name, u.avatar_url
		FROM updated up
		JOIN users u ON u.id = up.reporter_id
	`, id, status).Scan(
		&report.ID, &report.PostID, &report.Reason, &report.ReporterID,
		&report.Status, &report.CreatedAt, &report.UpdatedAt,
		&report.Reporter.ID, &report.Reporter.Username,
		&report.Reporter.DisplayName, &avatar,
	)
	if err != nil {
		return nil, err
	}
	report.Reporter.AvatarURL = nullString(avatar)
	return &report, nil
}

// CountPosts is useful for seed idempotency and health checks.
func (s *Store) CountPosts(ctx context.Context) (int, error) {
	var count int
	err := s.pool.QueryRow(ctx, `SELECT count(*) FROM posts`).Scan(&count)
	return count, err
}
