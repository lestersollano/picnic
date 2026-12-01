package storage

import (
	"bytes"
	"context"
	"fmt"
	"net/url"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	awsconfig "github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"

	"picnic/backend/internal/config"
)

// S3 stores uploaded images in Neon's S3-compatible object storage.
type S3 struct {
	client     *s3.Client
	presign    *s3.PresignClient
	bucket     string
	presignTTL time.Duration
}

type Settings struct {
	Endpoint   string
	AccessKey  string
	SecretKey  string
	Region     string
	Bucket     string
	PresignTTL time.Duration
}

func SettingsFromConfig(cfg *config.Config) Settings {
	return Settings{
		Endpoint:   cfg.S3Endpoint,
		AccessKey:  cfg.S3AccessKey,
		SecretKey:  cfg.S3SecretKey,
		Region:     cfg.S3Region,
		Bucket:     cfg.S3Bucket,
		PresignTTL: cfg.S3PresignTTL,
	}
}

func NewS3(ctx context.Context, settings Settings) (*S3, error) {
	if settings.Endpoint == "" || settings.AccessKey == "" || settings.SecretKey == "" || settings.Bucket == "" {
		return nil, fmt.Errorf("S3 settings are incomplete")
	}
	awsCfg, err := awsconfig.LoadDefaultConfig(ctx,
		awsconfig.WithRegion(settings.Region),
		awsconfig.WithCredentialsProvider(credentials.NewStaticCredentialsProvider(settings.AccessKey, settings.SecretKey, "")),
	)
	if err != nil {
		return nil, err
	}
	client := s3.NewFromConfig(awsCfg, func(options *s3.Options) {
		options.BaseEndpoint = aws.String(settings.Endpoint)
		options.UsePathStyle = true
	})
	return &S3{
		client:     client,
		presign:    s3.NewPresignClient(client),
		bucket:     settings.Bucket,
		presignTTL: settings.PresignTTL,
	}, nil
}

// Upload writes one object. The bucket stays private; readers get presigned
// URLs instead of public links.
func (s *S3) Upload(ctx context.Context, key string, data []byte, contentType string) error {
	_, err := s.client.PutObject(ctx, &s3.PutObjectInput{
		Bucket:      aws.String(s.bucket),
		Key:         aws.String(key),
		Body:        bytes.NewReader(data),
		ContentType: aws.String(contentType),
	})
	return err
}

// Ref is the database-stored reference for an uploaded object.
func (s *S3) Ref(key string) string {
	return "s3://" + s.bucket + "/" + strings.TrimPrefix(key, "/")
}

// Resolve turns an s3:// reference into a short-lived presigned GET URL. Plain
// http(s) URLs (used by seeded recipes) pass through unchanged.
func (s *S3) Resolve(ctx context.Context, ref string) string {
	if !strings.HasPrefix(ref, "s3://") {
		return ref
	}
	parsed, err := url.Parse(ref)
	if err != nil {
		return ref
	}
	key := strings.TrimPrefix(parsed.Path, "/")
	if parsed.Host != s.bucket || key == "" {
		return ref
	}
	presigned, err := s.presign.PresignGetObject(ctx, &s3.GetObjectInput{
		Bucket: aws.String(s.bucket),
		Key:    aws.String(key),
	}, func(options *s3.PresignOptions) {
		options.Expires = s.presignTTL
	})
	if err != nil {
		return ref
	}
	return presigned.URL
}

func (s *S3) Bucket() string { return s.bucket }
