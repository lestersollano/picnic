package auth

import "testing"

func TestHashAndCheckPassword(t *testing.T) {
	hash, err := HashPassword("picnic123")
	if err != nil {
		t.Fatal(err)
	}
	if !CheckPassword(hash, "picnic123") {
		t.Fatal("expected password to match")
	}
	if CheckPassword(hash, "wrong-password") {
		t.Fatal("expected wrong password to fail")
	}
}

func TestHashPasswordLength(t *testing.T) {
	if _, err := HashPassword("short"); err == nil {
		t.Fatal("expected short password to fail")
	}
}

func TestSessionTokensAreOpaqueAndHashed(t *testing.T) {
	first, err := NewSessionToken()
	if err != nil {
		t.Fatal(err)
	}
	second, err := NewSessionToken()
	if err != nil {
		t.Fatal(err)
	}
	if first == second {
		t.Fatal("tokens should be unique")
	}
	if first == HashToken(first) {
		t.Fatal("stored hash must not equal the token")
	}
	if HashToken(first) != HashToken(first) {
		t.Fatal("hash should be stable")
	}
}
