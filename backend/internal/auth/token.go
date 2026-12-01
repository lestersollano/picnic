package auth

import (
	"regexp"
	"strings"
)

var usernamePattern = regexp.MustCompile(`^[a-z0-9_.]{3,30}$`)

// ValidUsername reports whether a normalized handle is allowed.
func ValidUsername(username string) bool {
	return usernamePattern.MatchString(username)
}

// NormalizeEmail trims and lowercases an address.
func NormalizeEmail(email string) string {
	return strings.ToLower(strings.TrimSpace(email))
}

// NormalizeItemName collapses whitespace and lowercases a pantry item.
func NormalizeItemName(name string) string {
	return strings.Join(strings.Fields(strings.ToLower(strings.TrimSpace(name))), " ")
}
