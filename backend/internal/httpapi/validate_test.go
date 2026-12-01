package httpapi

import "testing"

func TestCleanStrings(t *testing.T) {
	got := cleanStrings([]string{" Eggs ", "eggs", "  bell   pepper ", "", "x"}, 2, 20)
	if len(got) != 2 {
		t.Fatalf("expected 2 values, got %v", got)
	}
	if got[0] != "Eggs" || got[1] != "bell pepper" {
		t.Fatalf("unexpected values: %v", got)
	}
}
