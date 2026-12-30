// WHAT THIS FILE IS FOR
// Holds everything the user chooses on the Cook tab before pressing "Cook":
// the ingredients and the preferences (diet, cuisine, time, servings, avoid).

// The fixed choices shown as buttons. "Any" means "no restriction".
const kDiets = ['Any', 'Vegetarian', 'Vegan'];
const kCuisines = ['Kerala', 'Any', 'Indian', 'Chinese', 'Italian', 'Mexican'];
const kTimeLimits = [15, 30, 45, 60]; // minutes

class CookSetup {
  const CookSetup({
    this.ingredients = const [], // a new user starts with an empty kitchen
    this.diet = 'Any',
    this.cuisine = 'Kerala', // the app began as a Kerala home cook
    this.maxMinutes = 30,
    this.servings = 2,
    this.avoid = '', // allergies or dislikes, typed freely
  });

  // Rebuilds the choices saved the last time the app was open.
  factory CookSetup.fromJson(Map<String, dynamic> json) {
    const defaults = CookSetup(); // used wherever a value is missing
    return CookSetup(
      ingredients: List<String>.from(json['ingredients'] as List? ?? const []),
      diet: json['diet'] as String? ?? defaults.diet,
      cuisine: json['cuisine'] as String? ?? defaults.cuisine,
      maxMinutes: json['maxMinutes'] as int? ?? defaults.maxMinutes,
      servings: json['servings'] as int? ?? defaults.servings,
      avoid: json['avoid'] as String? ?? defaults.avoid,
    );
  }

  final List<String> ingredients;
  final String diet;
  final String cuisine;
  final int maxMinutes;
  final int servings;
  final String avoid;

  // Objects here never change. To "edit" one, copyWith makes a new object with
  // the given fields replaced; `??` keeps the old value for all other fields.
  CookSetup copyWith({
    List<String>? ingredients,
    String? diet,
    String? cuisine,
    int? maxMinutes,
    int? servings,
    String? avoid,
  }) {
    return CookSetup(
      ingredients: ingredients ?? this.ingredients,
      diet: diet ?? this.diet,
      cuisine: cuisine ?? this.cuisine,
      maxMinutes: maxMinutes ?? this.maxMinutes,
      servings: servings ?? this.servings,
      avoid: avoid ?? this.avoid,
    );
  }

  Map<String, dynamic> toJson() => {
    'ingredients': ingredients,
    'diet': diet,
    'cuisine': cuisine,
    'maxMinutes': maxMinutes,
    'servings': servings,
    'avoid': avoid,
  };
}
