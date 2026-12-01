package seed

// DemoUser is a fixed demo identity. The seeder only inserts it when missing.
type DemoUser struct {
	Username    string
	Email       string
	DisplayName string
	Role        string
}

const DemoPassword = "picnic123"

var DemoUsers = []DemoUser{
	{Username: "maya_cooks", Email: "maya@picnic.app", DisplayName: "Maya Alvarez", Role: "user"},
	{Username: "theo.eats", Email: "theo@picnic.app", DisplayName: "Theo Santos", Role: "user"},
	{Username: "nina.picnic", Email: "nina@picnic.app", DisplayName: "Nina Reyes", Role: "user"},
	{Username: "sam_j", Email: "sam@picnic.app", DisplayName: "Sam Jimenez", Role: "user"},
	{Username: "kitchen.club", Email: "club@picnic.app", DisplayName: "Kitchen Club", Role: "user"},
	{Username: "picnic_admin", Email: "admin@picnic.app", DisplayName: "Picnic Admin", Role: "admin"},
}

type DemoRecipe struct {
	Title                string
	ImageURL             string
	Description          string
	Difficulty           string
	Kcal                 int
	ProteinGrams         int
	FatGrams             int
	Serving              int
	EstimatedTimeMinutes int
	Ingredients          []string
	Steps                []string
}

// DemoRecipes mirrors the ten recipes that used to live in the Flutter app.
var DemoRecipes = []DemoRecipe{
	{
		Title:       "Cheesy Spinach Omelette",
		ImageURL:    "https://images.unsplash.com/photo-1510693206972-df098062cb71?auto=format&fit=crop&w=1200&q=80",
		Description: "A fluffy three-egg omelette folded around wilted spinach and melting cheddar. Ten minutes, one pan.",
		Difficulty:  "easy", Kcal: 380, ProteinGrams: 26, FatGrams: 28, Serving: 1, EstimatedTimeMinutes: 10,
		Ingredients: []string{"eggs", "spinach", "cheddar cheese", "butter"},
		Steps: []string{
			"Beat the eggs with a pinch of salt and pepper.",
			"Melt half the butter in a non-stick pan and wilt the spinach for 1 minute.",
			"Add the rest of the butter, pour in the eggs and cook for 2 minutes.",
			"Scatter cheddar over one half, fold and slide onto a plate.",
		},
	},
	{
		Title:       "Garlic Butter Pasta",
		ImageURL:    "https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=1200&q=80",
		Description: "Silky pasta tossed in a garlicky butter sauce with a hit of black pepper.",
		Difficulty:  "easy", Kcal: 520, ProteinGrams: 16, FatGrams: 20, Serving: 2, EstimatedTimeMinutes: 15,
		Ingredients: []string{"pasta", "butter", "garlic"},
		Steps: []string{
			"Boil the pasta until al dente, reserving a cup of water.",
			"Melt the butter and gently fry the sliced garlic until fragrant.",
			"Toss in the pasta with a splash of reserved water until glossy.",
			"Season with black pepper and serve.",
		},
	},
	{
		Title:       "Egg Fried Rice",
		ImageURL:    "https://images.unsplash.com/photo-1603133872878-684f208fb84b?auto=format&fit=crop&w=1200&q=80",
		Description: "Yesterday's rice turned into a fast, savoury stir-fry with egg, carrots and soy.",
		Difficulty:  "easy", Kcal: 430, ProteinGrams: 18, FatGrams: 14, Serving: 2, EstimatedTimeMinutes: 15,
		Ingredients: []string{"rice", "eggs", "carrots", "onion", "soy sauce"},
		Steps: []string{
			"Scramble the beaten eggs in a hot wok and set aside.",
			"Fry the diced onion and carrot for 3 minutes.",
			"Add the cold rice and stir-fry for 3 minutes.",
			"Return the egg, add soy sauce and toss together.",
		},
	},
	{
		Title:       "Lemon Garlic Chicken",
		ImageURL:    "https://images.unsplash.com/photo-1590502593747-42a996133562?auto=format&fit=crop&w=1200&q=80",
		Description: "Golden pan-seared chicken finished with lemon, garlic and a glossy butter sauce.",
		Difficulty:  "easy", Kcal: 480, ProteinGrams: 46, FatGrams: 24, Serving: 2, EstimatedTimeMinutes: 25,
		Ingredients: []string{"chicken breast", "garlic", "lemons", "butter", "olive oil"},
		Steps: []string{
			"Season the chicken and sear in olive oil, 5-6 minutes per side.",
			"Rest the chicken, then cook butter and garlic for 30 seconds.",
			"Add lemon juice and a splash of water, scraping up the browned bits.",
			"Slice the chicken and spoon the sauce over.",
		},
	},
	{
		Title:       "Cheesy Mashed Potatoes",
		ImageURL:    "https://images.unsplash.com/photo-1604152135912-04a022e23696?auto=format&fit=crop&w=1200&q=80",
		Description: "Cloud-soft mash with warm milk, butter and a handful of sharp cheddar.",
		Difficulty:  "easy", Kcal: 410, ProteinGrams: 14, FatGrams: 22, Serving: 3, EstimatedTimeMinutes: 25,
		Ingredients: []string{"potatoes", "milk", "butter", "cheddar cheese"},
		Steps: []string{
			"Boil chunked potatoes in salted water for 15 minutes.",
			"Drain well and let them steam for a minute.",
			"Mash with warmed milk and butter.",
			"Stir through the grated cheddar and serve.",
		},
	},
	{
		Title:       "Chicken & Broccoli Stir-fry",
		ImageURL:    "https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=1200&q=80",
		Description: "Fast, glossy and packed with crunch, in a ginger soy glaze.",
		Difficulty:  "easy", Kcal: 420, ProteinGrams: 38, FatGrams: 16, Serving: 2, EstimatedTimeMinutes: 20,
		Ingredients: []string{"chicken breast", "garlic", "soy sauce", "onion", "broccoli", "ginger"},
		Steps: []string{
			"Slice the chicken thinly and toss with a little soy sauce.",
			"Stir-fry the chicken for 3 minutes and remove.",
			"Fry onion, garlic and ginger, then add broccoli with a splash of water.",
			"Return the chicken, add the remaining soy sauce and toss.",
		},
	},
	{
		Title:       "Bacon Cream Pasta",
		ImageURL:    "https://images.unsplash.com/photo-1612874742237-6526221588e3?auto=format&fit=crop&w=1200&q=80",
		Description: "A weeknight bowl of pasta, crisp bacon and a silky parmesan cream.",
		Difficulty:  "medium", Kcal: 680, ProteinGrams: 28, FatGrams: 38, Serving: 2, EstimatedTimeMinutes: 25,
		Ingredients: []string{"pasta", "bacon", "garlic", "butter", "cream", "parmesan"},
		Steps: []string{
			"Cook the pasta, keeping a cup of the water.",
			"Fry the bacon until crisp, then add the garlic.",
			"Add the cream and simmer for 2 minutes.",
			"Toss in the pasta and parmesan, loosening with pasta water.",
		},
	},
	{
		Title:       "Tomato Basil Soup",
		ImageURL:    "https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=1200&q=80",
		Description: "A velvety roasted tomato soup with fresh basil. Perfect with crusty bread.",
		Difficulty:  "easy", Kcal: 240, ProteinGrams: 6, FatGrams: 12, Serving: 4, EstimatedTimeMinutes: 35,
		Ingredients: []string{"tomatoes", "onion", "garlic", "butter", "olive oil", "vegetable stock", "bread"},
		Steps: []string{
			"Roast halved tomatoes with oil at 200 C for 25 minutes.",
			"Soften the onion and garlic in butter.",
			"Add tomatoes and stock, simmer for 10 minutes.",
			"Blend until smooth and serve with bread.",
		},
	},
	{
		Title:       "Tuna Melt Sandwich",
		ImageURL:    "https://images.unsplash.com/photo-1528735602780-2552fd46c7af?auto=format&fit=crop&w=1200&q=80",
		Description: "Golden, griddled bread stuffed with creamy tuna and melting cheddar.",
		Difficulty:  "easy", Kcal: 540, ProteinGrams: 30, FatGrams: 28, Serving: 2, EstimatedTimeMinutes: 15,
		Ingredients: []string{"tuna", "cheddar cheese", "butter", "onion", "bread", "mayonnaise"},
		Steps: []string{
			"Mix tuna with mayonnaise, chopped onion and pepper.",
			"Butter one side of each slice of bread.",
			"Fill with tuna and cheese, then close.",
			"Griddle 3 minutes per side until deep golden.",
		},
	},
	{
		Title:       "Shakshuka",
		ImageURL:    "https://images.unsplash.com/photo-1590412200988-a436970781fa?auto=format&fit=crop&w=1200&q=80",
		Description: "Eggs poached in a rich, spiced tomato and pepper sauce.",
		Difficulty:  "medium", Kcal: 420, ProteinGrams: 24, FatGrams: 26, Serving: 2, EstimatedTimeMinutes: 30,
		Ingredients: []string{"eggs", "tomatoes", "bell pepper", "onion", "garlic", "feta cheese", "bread"},
		Steps: []string{
			"Soften the onion and pepper in oil for 6 minutes.",
			"Add garlic and spices, then the tomatoes. Simmer 10 minutes.",
			"Make wells, crack in the eggs, cover and cook 6 minutes.",
			"Crumble over the feta and serve with bread.",
		},
	},
}

type DemoPost struct {
	Author   string
	Recipe   string
	Caption  string
	Images   []string
	LikedBy  []string
	AgeHours int
}

var DemoPosts = []DemoPost{
	{
		Author: "maya_cooks", Recipe: "Lemon Garlic Chicken",
		Caption: "Sunday market haul: peaches, basil, and fist-sized lemons. The fridge is officially full.",
		Images: []string{
			"https://images.unsplash.com/photo-1590502593747-42a996133562?auto=format&fit=crop&w=900&h=675&q=80",
			"https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&h=675&q=80",
		},
		LikedBy:  []string{"theo.eats", "nina.picnic", "sam_j"},
		AgeHours: 2,
	},
	{
		Author: "theo.eats", Recipe: "Cheesy Spinach Omelette",
		Caption: "A ten-minute omelette that still feels like a proper weekend breakfast. The secret is a pinch of salt in the eggs.",
		Images: []string{
			"https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445?auto=format&fit=crop&w=900&h=900&q=80",
		},
		LikedBy:  []string{"maya_cooks", "nina.picnic"},
		AgeHours: 5,
	},
	{
		Author: "nina.picnic", Recipe: "Egg Fried Rice",
		Caption: "Fridge clean-out fried rice: cabbage, three eggs, and yesterday's rice. Zero waste, all flavor.",
		Images: []string{
			"https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=900&h=1125&q=80",
			"https://images.unsplash.com/photo-1547592180-85f173990554?auto=format&fit=crop&w=900&h=1125&q=80",
			"https://images.unsplash.com/photo-1525351484163-7529414344d8?auto=format&fit=crop&w=900&h=1125&q=80",
		},
		LikedBy:  []string{"maya_cooks", "theo.eats", "sam_j", "kitchen.club"},
		AgeHours: 9,
	},
	{
		Author: "sam_j", Recipe: "Chicken & Broccoli Stir-fry",
		Caption: "First try at the ginger stir-fry. Better than expected, and faster than delivery.",
		Images: []string{
			"https://images.unsplash.com/photo-1603894584373-5ac82b2ae398?auto=format&fit=crop&w=900&h=675&q=80",
		},
		LikedBy:  []string{"nina.picnic"},
		AgeHours: 14,
	},
	{
		Author: "kitchen.club", Recipe: "Shakshuka",
		Caption: "The one ingredient we always keep stocked: chili crisp. What's yours?",
		Images: []string{
			"https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=900&h=900&q=80",
		},
		LikedBy:  []string{"maya_cooks", "theo.eats", "sam_j"},
		AgeHours: 24,
	},
}

// DemoPantry is only inserted when Maya has no pantry rows yet.
var DemoPantry = []string{
	"eggs", "milk", "cheddar cheese", "butter", "bell pepper",
	"onion", "garlic", "tomatoes", "spinach",
}
