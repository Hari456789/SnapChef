// WHAT THIS FILE IS FOR
// Defines the shape of a recipe. The AI answers in JSON (text), and the phone
// stores JSON too, so each class here can be built from JSON (`fromJson`) and
// turned back into JSON (`toJson`).

/// One ingredient line, e.g. "2 cups rice".
class RecipeIngredient {
  // `const` constructor: objects never change after they are created.
  const RecipeIngredient({
    required this.name, // every ingredient must have a name
    this.quantity = '', // the amount is optional, so it defaults to empty
    this.have = true, // assume the user owns it unless the AI says otherwise
  });

  // A `factory` constructor can run code before it creates the object.
  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      // `as String?` means "text or missing"; `?? ''` fills in a missing value.
      name: (json['name'] as String? ?? '').trim(),
      quantity: (json['quantity'] as String? ?? '').trim(),
      // Anything except an explicit `false` counts as "the user has it".
      have: json['have'] != false,
    );
  }

  final String name; // what it is: "rice"
  final String quantity; // how much: "2 cups"
  final bool have; // true = already in the kitchen, false = must be bought

  // Joins amount and name; trim() removes the gap when quantity is empty.
  String get label => '$quantity $name'.trim();

  // The reverse of fromJson: a plain map that jsonEncode can turn into text.
  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'have': have,
  };
}

/// One cooking step, with an optional timer.
class RecipeStep {
  const RecipeStep({required this.text, this.minutes = 0});

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    return RecipeStep(
      text: (json['text'] as String? ?? '').trim(),
      // JSON numbers may arrive as 5 or 5.0; `num` accepts both.
      minutes: (json['minutes'] as num? ?? 0).round(),
    );
  }

  final String text; // the instruction the cook reads
  final int minutes; // waiting time; 0 means "no timer needed"

  Map<String, dynamic> toJson() => {'text': text, 'minutes': minutes};
}

/// A complete recipe.
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.ingredients,
    required this.steps,
    this.description = '',
    this.cuisine = '',
    this.difficulty = '',
    this.minutes = 0,
    this.servings = 1,
    this.tip = '',
  });

  /// Builds a recipe from JSON. [id] is passed for new AI recipes, because the
  /// AI does not invent ids; recipes loaded from storage already contain one.
  factory Recipe.fromJson(Map<String, dynamic> json, {String? id}) {
    // Convert each raw list entry to an object and drop entries with no text.
    final ingredients = (json['ingredients'] as List? ?? const [])
        .map((e) => RecipeIngredient.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.name.isNotEmpty)
        .toList();
    final steps = (json['steps'] as List? ?? const [])
        .map((e) => RecipeStep.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.text.isNotEmpty)
        .toList();
    final title = (json['title'] as String? ?? '').trim();

    // Without these a recipe is unusable, so report it instead of showing a
    // half-empty page. The Cook screen displays this message to the user.
    if (title.isEmpty || ingredients.isEmpty || steps.isEmpty) {
      throw const FormatException(
        'The chef returned an incomplete recipe. Please try again.',
      );
    }

    return Recipe(
      id: id ?? json['id'] as String,
      title: title,
      description: (json['description'] as String? ?? '').trim(),
      cuisine: (json['cuisine'] as String? ?? '').trim(),
      difficulty: (json['difficulty'] as String? ?? '').trim(),
      minutes: (json['minutes'] as num? ?? 0).round(),
      servings: (json['servings'] as num? ?? 1).round(),
      ingredients: ingredients,
      steps: steps,
      tip: (json['tip'] as String? ?? '').trim(),
    );
  }

  final String id; // unique value used to find this recipe in saved lists
  final String title; // dish name
  final String description; // one-sentence summary
  final String cuisine; // e.g. "Kerala"
  final String difficulty; // "Easy", "Medium" or "Hard"
  final int minutes; // total cooking time
  final int servings; // how many people it feeds
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final String tip; // optional advice from the chef

  // Only the ingredients that the user still has to buy.
  List<RecipeIngredient> get missing =>
      ingredients.where((e) => !e.have).toList();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'cuisine': cuisine,
    'difficulty': difficulty,
    'minutes': minutes,
    'servings': servings,
    // Child objects must be converted as well.
    'ingredients': ingredients.map((e) => e.toJson()).toList(),
    'steps': steps.map((e) => e.toJson()).toList(),
    'tip': tip,
  };

  /// A plain-text version for the "Copy recipe" button.
  String toPlainText() {
    // StringBuffer joins many lines efficiently.
    final out = StringBuffer(title);
    out.write('\n$minutes min, serves $servings\n\nIngredients\n');
    for (final item in ingredients) {
      out.write('- ${item.label}\n');
    }
    out.write('\nSteps\n');
    // A counted loop, because the step number is printed (i starts at 0).
    for (var i = 0; i < steps.length; i++) {
      out.write('${i + 1}. ${steps[i].text}\n');
    }
    if (tip.isNotEmpty) out.write('\nTip: $tip\n');
    return out.toString().trim();
  }
}
