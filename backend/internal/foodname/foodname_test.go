package foodname

import "testing"

func TestNormalizeKeepsOnlyTheGenericIngredient(t *testing.T) {
	tests := []struct {
		name string
		in   string
		want string
	}{
		{name: "plain", in: "milk", want: "milk"},
		{name: "oil", in: "olive oil", want: "olive oil"},
		{name: "water", in: "bottled water", want: "water"},
		{name: "spoiled", in: "spoiled milk", want: "milk"},
		{name: "used", in: "used oil", want: "oil"},
		{name: "spoons", in: "3 spoons olive oil", want: "olive oil"},
		{name: "quantified", in: "2 medium tomatoes, diced", want: "tomatoes"},
		{name: "pasta", in: "80 g small pasta (orzo or broken spaghetti)", want: "pasta"},
		{name: "garlic", in: "3 garlic cloves, thinly sliced", want: "garlic"},
		{name: "onion", in: "1 small onion, finely diced", want: "onion"},
		{name: "eggs", in: "4 large eggs", want: "eggs"},
		{name: "cheese", in: "30 g cheddar cheese, grated", want: "cheddar cheese"},
		{name: "rice", in: "cooked rice (leftover)", want: "rice"},
		{name: "bread", in: "crusty bread", want: "bread"},
		{name: "sandwich bread", in: "sandwich bread", want: "bread"},
		{name: "lemons", in: "preserved lemons", want: "lemons"},
		{name: "tuna", in: "canned tuna", want: "tuna"},
		{name: "ginger", in: "fresh ginger", want: "ginger"},
		{name: "herbs", in: "fresh herbs", want: "herbs"},
		{name: "cream", in: "heavy cream", want: "cream"},
		{name: "seasoning", in: "Salt and pepper to taste", want: ""},
		{name: "empty", in: "   ", want: ""},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := Normalize(tt.in); got != tt.want {
				t.Fatalf("Normalize(%q) = %q, want %q", tt.in, got, tt.want)
			}
		})
	}
}

func TestNormalizeAllDeduplicates(t *testing.T) {
	got := NormalizeAll([]string{"2 medium tomatoes, diced", "tomatoes", "milk", "60 ml milk", ""})
	if len(got) != 2 || got[0] != "tomatoes" || got[1] != "milk" {
		t.Fatalf("unexpected names: %#v", got)
	}
}
