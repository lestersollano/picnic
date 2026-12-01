package services

import "testing"

func TestParseDetectedItemsNormalizesAndDeduplicates(t *testing.T) {
	raw := "```json\n{\"items\":[{\"name\":\" Eggs \",\"confidence\":\"HIGH\"},{\"name\":\"eggs\",\"confidence\":\"low\"},{\"name\":\"Tomatoes\",\"confidence\":\"uncertain\"},{\"name\":\"\",\"confidence\":\"high\"}]}\n```"
	items, err := parseDetectedItems(raw)
	if err != nil {
		t.Fatal(err)
	}
	if len(items) != 2 {
		t.Fatalf("expected 2 items, got %d: %+v", len(items), items)
	}
	if items[0].Name != "eggs" || items[0].Confidence != "high" {
		t.Fatalf("unexpected first item: %+v", items[0])
	}
	if items[1].Name != "tomatoes" || items[1].Confidence != "high" {
		t.Fatalf("unexpected second item: %+v", items[1])
	}
}

func TestParseDetectedItemsKeepsOnlyGenericNames(t *testing.T) {
	raw := `{"items":[{"name":"Spoiled milk","confidence":"high"},{"name":"3 spoons olive oil","confidence":"high"},{"name":"bottled water","confidence":"low"},{"name":"2 medium tomatoes, diced","confidence":"high"},{"name":"Salt and pepper to taste","confidence":"high"}]}`
	items, err := parseDetectedItems(raw)
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"milk", "olive oil", "water", "tomatoes"}
	if len(items) != len(want) {
		t.Fatalf("expected %d items, got %d: %+v", len(want), len(items), items)
	}
	for i, name := range want {
		if items[i].Name != name {
			t.Fatalf("item %d = %q, want %q", i, items[i].Name, name)
		}
	}
}

func TestParseDetectedItemsRejectsProse(t *testing.T) {
	if _, err := parseDetectedItems("I cannot see a fridge."); err == nil {
		t.Fatal("expected prose to be rejected")
	}
}
