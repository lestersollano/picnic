package httpapi

import (
	"io"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

func (s *Server) uploadImage(c *gin.Context) {
	user, _ := currentUser(c)
	if s.storage == nil {
		fail(c, http.StatusServiceUnavailable, "storage_unavailable", "Image storage is not configured.")
		return
	}
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, s.cfg.MaxUploadBytes+1<<20)
	file, header, err := c.Request.FormFile("file")
	if err != nil {
		fail(c, http.StatusUnprocessableEntity, "missing_file", "Attach an image in the file field.")
		return
	}
	defer file.Close()
	if header.Size > s.cfg.MaxUploadBytes {
		fail(c, http.StatusRequestEntityTooLarge, "file_too_large", "Images must be 10 MB or smaller.")
		return
	}
	data, err := io.ReadAll(io.LimitReader(file, s.cfg.MaxUploadBytes+1))
	if err != nil || int64(len(data)) > s.cfg.MaxUploadBytes {
		fail(c, http.StatusBadRequest, "invalid_file", "Could not read that image.")
		return
	}
	mime := http.DetectContentType(data)
	if !allowedImageType(mime) {
		fail(c, http.StatusUnsupportedMediaType, "unsupported_image", "Images must be JPEG, PNG, WebP or GIF.")
		return
	}
	key := "users/" + user.ID.String() + "/uploads/" + uuid.NewString() + extensionForMIME(mime)
	if err := s.storage.Upload(c.Request.Context(), key, data, mime); err != nil {
		fail(c, http.StatusBadGateway, "upload_failed", "Could not store that image.")
		return
	}
	ref := s.storage.Ref(key)
	url := s.resolveImage(c, ref)
	c.JSON(http.StatusCreated, gin.H{
		"key":      ref,
		"imageUrl": url,
		"url":      url,
	})
}
