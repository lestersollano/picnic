package httpapi

import (
	"errors"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5"
)

// listUsers returns every account, admins first, for the roles screen.
func (s *Server) listUsers(c *gin.Context) {
	users, err := s.store.ListUsers(c.Request.Context())
	if err != nil {
		fail(c, http.StatusInternalServerError, "users_failed", "Could not load the accounts.")
		return
	}
	for i := range users {
		s.resolveUser(c, &users[i])
	}
	c.JSON(http.StatusOK, gin.H{"users": users})
}

type updateUserRoleRequest struct {
	Role string `json:"role"`
}

// updateUserRole promotes a user to admin or turns an admin back into a user.
// Admins cannot change their own role, so the last signed-in admin cannot
// accidentally lock themselves out of the moderation tools.
func (s *Server) updateUserRole(c *gin.Context) {
	admin, ok := currentUser(c)
	if !ok {
		fail(c, http.StatusUnauthorized, "unauthorized", "Sign in to continue.")
		return
	}
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	if id == admin.ID {
		fail(c, http.StatusForbidden, "cannot_change_own_role", "You cannot change your own role.")
		return
	}
	var request updateUserRoleRequest
	if !bindJSON(c, &request) {
		return
	}
	role := strings.ToLower(strings.TrimSpace(request.Role))
	if role != "admin" && role != "user" {
		fail(c, http.StatusUnprocessableEntity, "invalid_role", "role must be admin or user.")
		return
	}
	user, err := s.store.UpdateUserRole(c.Request.Context(), id, role)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "user_not_found", "That account does not exist.")
			return
		}
		fail(c, http.StatusInternalServerError, "role_failed", "Could not update that account.")
		return
	}
	s.resolveUser(c, user)
	c.JSON(http.StatusOK, gin.H{"user": user})
}

func (s *Server) listReports(c *gin.Context) {
	status := strings.ToLower(strings.TrimSpace(c.Query("status")))
	if status != "" && status != "pending" && status != "resolved" {
		fail(c, http.StatusUnprocessableEntity, "invalid_status", "status must be pending or resolved.")
		return
	}
	reports, err := s.store.ListReports(c.Request.Context(), status)
	if err != nil {
		fail(c, http.StatusInternalServerError, "reports_failed", "Could not load reports.")
		return
	}
	for i := range reports {
		s.resolvePost(c, reports[i].Post)
		s.resolveUserSummary(c, &reports[i].Reporter)
	}
	c.JSON(http.StatusOK, gin.H{"reports": reports})
}

type updateReportRequest struct {
	Status string `json:"status"`
}

type moderatePostRequest struct {
	Action string `json:"action"`
}

// moderatePost applies an admin decision to a whole reported post. "keep"
// resolves every report on the post; "remove" also hides it from public feeds.
func (s *Server) moderatePost(c *gin.Context) {
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	var request moderatePostRequest
	if !bindJSON(c, &request) {
		return
	}
	action := strings.ToLower(strings.TrimSpace(request.Action))
	if action != "keep" && action != "remove" {
		fail(c, http.StatusUnprocessableEntity, "invalid_action", "action must be keep or remove.")
		return
	}

	ctx := c.Request.Context()
	var resolved int
	var err error
	if action == "keep" {
		resolved, err = s.store.ResolveReportsForPost(ctx, id)
	} else {
		resolved, err = s.store.RemovePostByAdmin(ctx, id)
	}
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "post_not_found", "That post does not exist.")
			return
		}
		fail(c, http.StatusInternalServerError, "moderation_failed", "Could not update that post.")
		return
	}

	post, err := s.store.GetPost(ctx, id, s.viewerID(c))
	if err != nil {
		fail(c, http.StatusInternalServerError, "moderation_failed", "Could not load that post.")
		return
	}
	s.resolvePost(c, post)
	c.JSON(http.StatusOK, gin.H{"post": post, "resolvedCount": resolved})
}

func (s *Server) updateReport(c *gin.Context) {
	id, ok := parseID(c, "id")
	if !ok {
		return
	}
	var request updateReportRequest
	if !bindJSON(c, &request) {
		return
	}
	status := strings.ToLower(strings.TrimSpace(request.Status))
	if status != "pending" && status != "resolved" {
		fail(c, http.StatusUnprocessableEntity, "invalid_status", "status must be pending or resolved.")
		return
	}
	report, err := s.store.UpdateReportStatus(c.Request.Context(), id, status)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			fail(c, http.StatusNotFound, "report_not_found", "That report does not exist.")
			return
		}
		fail(c, http.StatusInternalServerError, "report_failed", "Could not update that report.")
		return
	}
	s.resolvePost(c, report.Post)
	s.resolveUserSummary(c, &report.Reporter)
	c.JSON(http.StatusOK, gin.H{"report": report})
}
