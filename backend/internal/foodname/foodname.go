// Package foodname turns model-written ingredient labels into plain,
// generic grocery names. The vision detector and the recipe generator both
// receive free-form names from the model, and those names sometimes carry
// quantities, packaging, condition, preparation or brand words. Keeping the
// rule in one place means every AI path produces the same vocabulary.
package foodname

import (
	"regexp"
	"strings"
	"unicode"
)

var (
	parentheticalPattern = regexp.MustCompile(`\([^)]*\)|\[[^\]]*\]`)
	whitespacePattern    = regexp.MustCompile(`\s+`)
)

// quantityWords are spelled-out counts that can open an ingredient label.
var quantityWords = map[string]bool{
	"a": true, "an": true, "one": true, "two": true, "three": true,
	"four": true, "five": true, "six": true, "seven": true, "eight": true,
	"nine": true, "ten": true, "eleven": true, "twelve": true, "dozen": true,
	"half": true, "quarter": true,
}

// unitWords are measurements, containers and countable pieces. They are only
// removed while reading the leading quantity phrase, so "chicken breast" keeps
// its cut name while "2 chicken breasts" becomes "chicken".
var unitWords = map[string]bool{
	"g": true, "gr": true, "gram": true, "grams": true, "kg": true, "mg": true,
	"ml": true, "l": true, "liter": true, "liters": true, "litre": true, "litres": true,
	"tbsp": true, "tablespoon": true, "tablespoons": true,
	"tsp": true, "teaspoon": true, "teaspoons": true,
	"cup": true, "cups": true, "oz": true, "ounce": true, "ounces": true,
	"lb": true, "lbs": true, "pound": true, "pounds": true,
	"can": true, "cans": true, "tin": true, "tins": true, "jar": true, "jars": true,
	"packet": true, "packets": true, "package": true, "packages": true, "pkg": true,
	"bunch": true, "bunches": true, "piece": true, "pieces": true,
	"slice": true, "slices": true, "sprig": true, "sprigs": true,
	"pinch": true, "pinches": true, "handful": true, "handfuls": true,
	"stick": true, "sticks": true, "knob": true, "knobs": true,
	"clove": true, "cloves": true, "spoon": true, "spoons": true,
	"scoop": true, "scoops": true, "dash": true, "dashes": true,
	"head": true, "heads": true, "stalk": true, "stalks": true,
	"fillet": true, "fillets": true, "breast": true, "breasts": true,
	"thigh": true, "thighs": true,
}

// descriptorWords are size, condition, packaging, brand-neutral quality and
// preparation words. They describe an ingredient instead of naming it.
var descriptorWords = map[string]bool{
	"small": true, "medium": true, "large": true, "big": true, "jumbo": true,
	"mini": true, "baby": true, "whole": true, "half": true,
	"fresh": true, "frozen": true, "chilled": true, "dried": true, "dehydrated": true,
	"canned": true, "tinned": true, "bottled": true, "packaged": true,
	"boxed": true, "jarred": true, "vacuum-packed": true,
	"cooked": true, "uncooked": true, "raw": true, "leftover": true,
	"ripe": true, "overripe": true, "unripe": true,
	"spoiled": true, "expired": true, "moldy": true, "mouldy": true,
	"stale": true, "old": true, "used": true, "bad": true,
	"organic": true, "homemade": true, "store-bought": true, "storebought": true,
	"unsalted": true, "salted": true, "unsweetened": true, "sweetened": true,
	"boneless": true, "skinless": true, "extra": true, "virgin": true,
	"heavy": true, "light": true, "short": true, "sandwich": true,
	"preserved": true, "pickled": true, "smoked": true, "cured": true,
	"toasted": true, "crusty": true, "softened": true, "melted": true,
	"chopped": true, "diced": true, "minced": true, "sliced": true,
	"grated": true, "shredded": true, "ground": true, "crushed": true,
	"peeled": true, "cubed": true, "halved": true, "quartered": true,
	"beaten": true, "whisked": true, "drained": true, "rinsed": true,
	"trimmed": true, "deseeded": true, "seeded": true, "pitted": true,
	"zested": true, "juiced": true, "squeezed": true, "torn": true,
	"crumbled": true, "roasted": true, "grilled": true, "fried": true,
	"boiled": true, "steamed": true, "thinly": true, "thickly": true,
	"finely": true, "roughly": true, "coarsely": true,
	"low-fat": true, "fat-free": true, "reduced-fat": true,
}

var trailingPhrases = []string{
	" to taste", " for garnish", " for serving", " as needed",
	" optional", " divided", " plus more", " for frying", " for cooking",
}

// Normalize returns a lowercase, generic ingredient name. It removes a leading
// quantity and unit, parenthetical notes, preparation clauses, packaging and
// condition adjectives. It returns "" when nothing usable is left (for
// example "salt and pepper to taste", which is a seasoning instruction rather
// than one pantry item).
func Normalize(raw string) string {
	name := strings.ToLower(strings.TrimSpace(raw))
	if name == "" {
		return ""
	}

	name = parentheticalPattern.ReplaceAllString(name, " ")
	if i := strings.IndexAny(name, ",;"); i >= 0 {
		name = name[:i]
	}
	if i := strings.Index(name, " - "); i >= 0 {
		name = name[:i]
	}
	if i := strings.Index(name, " with "); i >= 0 {
		name = name[:i]
	}
	for _, phrase := range trailingPhrases {
		name = strings.TrimSuffix(name, phrase)
	}

	tokens := strings.Fields(name)

	// Skip the leading count and measurement phrase. Descriptors are skipped
	// too, so "2 medium tomatoes" reaches "tomatoes" in one pass.
	i := 0
	for i < len(tokens) {
		token := cleanToken(tokens[i])
		if token == "" {
			i++
			continue
		}
		if quantityWords[token] || isQuantityToken(token) || unitWords[token] || descriptorWords[token] {
			unit := unitWords[token]
			i++
			if unit {
				for i < len(tokens) && cleanToken(tokens[i]) == "of" {
					i++
				}
			}
			continue
		}
		if token == "of" {
			i++
			continue
		}
		break
	}

	out := make([]string, 0, len(tokens)-i)
	for _, rawToken := range tokens[i:] {
		token := cleanToken(rawToken)
		if token == "" || token == "of" || descriptorWords[token] {
			continue
		}
		// "garlic cloves" and "garlic clove" name the same pantry item as
		// "garlic"; keep the spice "cloves" when it stands alone.
		if (token == "clove" || token == "cloves") && len(out) > 0 && out[len(out)-1] == "garlic" {
			continue
		}
		out = append(out, token)
	}

	name = strings.Join(out, " ")
	name = strings.Trim(name, " -")
	name = whitespacePattern.ReplaceAllString(name, " ")
	if name == "" || name == "salt and pepper" || name == "salt pepper" {
		return ""
	}
	return name
}

// NormalizeAll normalizes and deduplicates a list of names, preserving the
// original order.
func NormalizeAll(values []string) []string {
	out := make([]string, 0, len(values))
	seen := make(map[string]bool, len(values))
	for _, value := range values {
		name := Normalize(value)
		if name == "" || seen[name] {
			continue
		}
		seen[name] = true
		out = append(out, name)
	}
	return out
}

func cleanToken(token string) string {
	return strings.Trim(token, ".,;:!?()[]{}\"'")
}

func isQuantityToken(token string) bool {
	token = strings.Trim(token, ".,")
	if token == "" {
		return false
	}
	hasDigit := false
	for _, r := range token {
		switch {
		case unicode.IsDigit(r):
			hasDigit = true
		case r == '/', r == '.', r == '-', r == '\u2013', r == '\u2014':
			// Fraction and range separators are part of a quantity.
		case strings.ContainsRune("\u00bc\u00bd\u00be\u2150\u2151\u2152\u2153\u2154\u2155\u2156\u2157\u2158\u2159\u215a\u215b\u215c\u215d\u215e", r):
			hasDigit = true
		default:
			return false
		}
	}
	return hasDigit
}
