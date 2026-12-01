package httpapi

import (
	"fmt"
	"io"
	"log"
	"net/http"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"picnic/backend/internal/models"
	"picnic/backend/internal/services"
)

const maxScanBodyBytes = 42 << 20

// maxFridgePhotos matches the most photos one scan accepts, so the fridge page
// can show the latest scan without paging.
const maxFridgePhotos = 6

// getFridge returns what the signed-in user's fridge currently holds: their
// saved ingredients and the photos from their latest scans.
func (s *Server) getFridge(c *gin.Context) {
	user, _ := currentUser(c)

	items, err := s.store.ListPantry(c.Request.Context(), user.ID)
	if err != nil {
		fail(c, http.StatusInternalServerError, "fridge_failed", "Could not load your fridge items.")
		return
	}
	photos, err := s.store.ListCurrentFridgePhotos(c.Request.Context(), user.ID, maxFridgePhotos)
	if err != nil {
		fail(c, http.StatusInternalServerError, "fridge_failed", "Could not load your fridge photos.")
		return
	}
	for i := range photos {
		photos[i].ImageURL = s.resolveImage(c, photos[i].ImageURL)
	}
	c.JSON(http.StatusOK, models.FridgeState{Items: items, Photos: photos})
}

func (s *Server) scanFridge(c *gin.Context) {
	user, _ := currentUser(c)
	if s.detector == nil {
		fail(c, http.StatusServiceUnavailable, "detector_unavailable", "Fridge detection is not configured.")
		return
	}

	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, maxScanBodyBytes)
	if err := c.Request.ParseMultipartForm(8 << 20); err != nil {
		fail(c, http.StatusBadRequest, "invalid_photos", "Could not read the uploaded photos.")
		return
	}
	if c.Request.MultipartForm != nil {
		defer c.Request.MultipartForm.RemoveAll()
	}

	files := c.Request.MultipartForm.File["photos"]
	if len(files) == 0 {
		files = c.Request.MultipartForm.File["file"]
	}
	if len(files) == 0 {
		fail(c, http.StatusUnprocessableEntity, "missing_photos", "Add at least one fridge photo.")
		return
	}
	if len(files) > 6 {
		fail(c, http.StatusUnprocessableEntity, "too_many_photos", "Add at most 6 fridge photos.")
		return
	}

	images := make([]services.ImageInput, 0, len(files))
	total := int64(0)
	for _, header := range files {
		if header.Size > s.cfg.MaxUploadBytes {
			fail(c, http.StatusRequestEntityTooLarge, "photo_too_large", "Each photo must be 10 MB or smaller.")
			return
		}
		total += header.Size
		if total > maxScanBodyBytes {
			fail(c, http.StatusRequestEntityTooLarge, "photos_too_large", "The photos are too large in total.")
			return
		}
		file, err := header.Open()
		if err != nil {
			fail(c, http.StatusBadRequest, "invalid_photos", "Could not read one of the photos.")
			return
		}
		data, readErr := io.ReadAll(io.LimitReader(file, s.cfg.MaxUploadBytes+1))
		_ = file.Close()
		if readErr != nil {
			fail(c, http.StatusBadRequest, "invalid_photos", "Could not read one of the photos.")
			return
		}
		if int64(len(data)) > s.cfg.MaxUploadBytes {
			fail(c, http.StatusRequestEntityTooLarge, "photo_too_large", "Each photo must be 10 MB or smaller.")
			return
		}
		mime := http.DetectContentType(data)
		if !allowedImageType(mime) {
			fail(c, http.StatusUnsupportedMediaType, "unsupported_image", "Photos must be JPEG, PNG, WebP or GIF.")
			return
		}
		images = append(images, services.ImageInput{Data: data, MIMEType: mime})
	}

	vocabulary, err := s.store.ListItemNames(c.Request.Context())
	if err != nil {
		vocabulary = nil
	}
	detected, err := s.detector.Detect(c.Request.Context(), images, vocabulary)
	if err != nil {
		log.Printf("fridge scan failed: %v", err)
		fail(c, http.StatusBadGateway, "detection_failed", "The vision service could not read those photos. Try again.")
		return
	}

	photos := make([]models.PostImage, 0, len(images))
	if s.storage != nil {
		// All photos from one request share a scan id so the pantry page can
		// switch to this set as a whole once the AI recipes are generated.
		scanID := uuid.New()
		for i, image := range images {
			key := fmt.Sprintf("users/%s/fridge/%s%s", user.ID, uuid.NewString(), extensionForMIME(image.MIMEType))
			if err := s.storage.Upload(c.Request.Context(), key, image.Data, image.MIMEType); err != nil {
				log.Printf("fridge photo upload failed: %v", err)
				continue
			}
			ref := s.storage.Ref(key)
			id, err := s.store.InsertUserPhoto(c.Request.Context(), user.ID, scanID, ref)
			if err != nil {
				log.Printf("fridge photo record failed: %v", err)
				continue
			}
			photos = append(photos, models.PostImage{
				ID: id, ImageURL: s.resolveImage(c, ref), Sequence: i,
			})
		}
	}

	c.JSON(http.StatusOK, models.ScanResult{Items: detected, Photos: photos})
}

func allowedImageType(mime string) bool {
	switch mime {
	case "image/jpeg", "image/png", "image/webp", "image/gif":
		return true
	default:
		return false
	}
}

func extensionForMIME(mime string) string {
	switch mime {
	case "image/png":
		return ".png"
	case "image/webp":
		return ".webp"
	case "image/gif":
		return ".gif"
	default:
		return ".jpg"
	}
}
