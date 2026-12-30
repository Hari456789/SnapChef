// WHAT THIS FILE IS FOR
// All communication with the AI (Gemini, through Firebase AI Logic):
//   1. createRecipe      - ingredients and preferences in, one recipe out
//   2. detectIngredients - photo in, list of ingredient names out
//   3. chefErrorMessage  - turns technical errors into friendly sentences

import 'dart:async'; // TimeoutException
import 'dart:convert'; // jsonDecode

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart'; // Uint8List and debugPrint

import '../models/cook_setup.dart';
import '../models/recipe.dart';

const kModelName = 'gemini-3.6-flash'; // exact name from the docs
const kChefTimeout = Duration(seconds: 60); // stop waiting after this long

// Gemini can "think" before it answers. Recipes and photo labels are simple
// tasks, so the minimal level gives good answers with much less waiting.
final _quickThinking = ThinkingConfig.withThinkingLevel(ThinkingLevel.minimal);

/// What the app needs from a chef. The screens depend on this description and
/// not on Gemini, so tests can plug in a fake chef.
abstract class ChefService {
  /// [avoidTitles] are recent dishes that should not be suggested again.
  Future<Recipe> createRecipe(
    CookSetup setup, {
    List<String> avoidTitles = const [],
  });

  Future<List<String>> detectIngredients(Uint8List photo);
}

/// Builds the instructions for one recipe.
String buildRecipePrompt(
  CookSetup setup, {
  List<String> avoidTitles = const [],
}) {
  // Each entry is one line of the prompt. ${...} inserts a value, and
  // `if (...) 'line'` adds a line only when it is needed.
  return [
    'ROLE: You are a friendly home cook who writes clear recipes.',
    'TASK: Suggest ONE dish using these ingredients: '
        '${setup.ingredients.join(', ')}.',
    'RULES:',
    '- It must be ready in ${setup.maxMinutes} minutes or less.',
    '- It must serve ${setup.servings}.',
    if (setup.cuisine != 'Any') '- Cuisine: ${setup.cuisine}.',
    if (setup.diet != 'Any') '- It must be strictly ${setup.diet}.',
    if (setup.avoid.trim().isNotEmpty)
      '- Never use these, or anything containing them: ${setup.avoid.trim()}.',
    if (avoidTitles.isNotEmpty)
      '- Suggest something different from: ${avoidTitles.join(', ')}.',
    '- Not every listed ingredient has to be used.',
    '- Set "have" to true for listed ingredients and for water, salt and oil. '
        'Set it to false for everything else, and keep those few.',
    '- In "quantity" write only the amount, such as "300 g". Put any '
        'preparation after the name, such as "chicken, cut small".',
    '- Write 4 to 8 short steps. Set "minutes" on a step only when the cook '
        'has to wait or time something; otherwise use 0.',
    '- If the listed items are not food, use an empty title.',
  ].join('\n'); // one rule per line
}

/// The real chef.
class GeminiChef implements ChefService {
  // `late final` creates the model on first use, after Firebase has started.
  late final _recipeModel = FirebaseAI.googleAI().generativeModel(
    model: kModelName,
    generationConfig: GenerationConfig(
      thinkingConfig: _quickThinking,
      responseMimeType: 'application/json', // answer with JSON, not prose
      // The schema is a form that the AI must fill in, so the app always
      // receives the same fields and never has to guess where a step starts.
      responseSchema: Schema.object(
        properties: {
          'title': Schema.string(),
          'description': Schema.string(description: 'One short sentence'),
          'cuisine': Schema.string(),
          'difficulty': Schema.string(description: 'Easy, Medium or Hard'),
          'minutes': Schema.integer(description: 'Total time in minutes'),
          'servings': Schema.integer(),
          'ingredients': Schema.array(
            items: Schema.object(
              properties: {
                'name': Schema.string(),
                'quantity': Schema.string(description: 'For example 2 cups'),
                'have': Schema.boolean(),
              },
            ),
          ),
          'steps': Schema.array(
            items: Schema.object(
              properties: {
                'text': Schema.string(),
                'minutes': Schema.integer(),
              },
            ),
          ),
          'tip': Schema.string(description: 'One short cooking tip'),
        },
      ),
    ),
  );

  // A second model setup whose answer is simply a list of words.
  late final _photoModel = FirebaseAI.googleAI().generativeModel(
    model: kModelName,
    generationConfig: GenerationConfig(
      thinkingConfig: _quickThinking,
      responseMimeType: 'application/json',
      responseSchema: Schema.array(items: Schema.string()),
    ),
  );

  @override
  Future<Recipe> createRecipe(
    CookSetup setup, {
    List<String> avoidTitles = const [],
  }) async {
    final prompt = buildRecipePrompt(setup, avoidTitles: avoidTitles);
    final json = await _ask(_recipeModel, Content.text(prompt));
    // The prompt asks for an empty title when the items are not food.
    if (((json as Map)['title'] as String? ?? '').trim().isEmpty) {
      throw const FormatException(
        'The chef could not make a dish from these. Please check your '
        'ingredients.',
      );
    }
    return Recipe.fromJson(
      Map<String, dynamic>.from(json),
      // The current time in microseconds is a simple unique id.
      id: DateTime.now().microsecondsSinceEpoch.toString(),
    );
  }

  @override
  Future<List<String>> detectIngredients(Uint8List photo) async {
    // `multi` sends text and an image together in one message.
    final request = Content.multi([
      const TextPart(
        'List the food ingredients you can clearly see in this photo. '
        'Use short, common English names such as "tomato". '
        'Return an empty list if there is no food.',
      ),
      InlineDataPart(imageMimeType(photo), photo),
    ]);
    final json = await _ask(_photoModel, request);
    return List<String>.from(json as List);
  }

  /// Sends one request and decodes the JSON answer.
  Future<dynamic> _ask(GenerativeModel model, Content content) async {
    final watch = Stopwatch()..start(); // measures how long the AI takes
    final response = await model
        .generateContent([content])
        .timeout(kChefTimeout); // throws TimeoutException when it is too slow
    if (kDebugMode) {
      // Tokens are the pieces of words that the AI reads and writes.
      final usage = response.usageMetadata;
      debugPrint(
        'Chef answered in ${watch.elapsed.inMilliseconds} ms, '
        'thinking ${usage?.thoughtsTokenCount ?? 0} tokens, '
        'answer ${usage?.candidatesTokenCount ?? 0} tokens',
      );
    }
    final text = response.text?.trim() ?? '';
    if (text.isEmpty) {
      throw const FormatException(
        'The chef returned an empty response. Please try again.',
      );
    }
    try {
      return jsonDecode(text);
    } on FormatException {
      // The answer was cut off. Replace the technical message with ours.
      throw const FormatException(
        'The chef\'s answer was unreadable. Please try again.',
      );
    }
  }
}

/// Finds the image type from the file's first bytes, its "signature". This is
/// more reliable than the file name, which is often missing on the web.
String imageMimeType(Uint8List bytes) {
  // True when [text] is found at position [start] of the file.
  bool has(int start, String text) =>
      bytes.length >= start + text.length &&
      String.fromCharCodes(bytes, start, start + text.length) == text;

  if (has(1, 'PNG')) return 'image/png';
  if (has(8, 'WEBP')) return 'image/webp';
  if (has(4, 'ftyphei') || has(4, 'ftypmif1')) return 'image/heic'; // iPhone
  return 'image/jpeg'; // what phone cameras normally produce
}

/// Turns any error into a sentence that tells the user what to do next.
String chefErrorMessage(Object error) {
  debugPrint('Chef error: $error'); // full details for the developer
  if (error is TimeoutException) {
    return 'The chef took too long to answer. Please try again, and check '
        'your internet if this keeps happening.';
  }
  // FormatExceptions thrown in this app already have friendly messages.
  if (error is FormatException) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('socketexception') ||
      message.contains('failed host lookup') ||
      message.contains('failed to fetch') || // how browsers say "offline"
      message.contains('network')) {
    return 'No internet connection. Please reconnect and try again.';
  }
  if (message.contains('quota') || message.contains('resource-exhausted')) {
    return 'Recipe limit reached for now. Please wait a moment and try again.';
  }
  // Browsers write "App Check"; Android writes "firebase_app_check".
  // [ _-] accepts a space, an underscore or a hyphen between the words.
  if (message.contains(RegExp('app[ _-]check'))) {
    // Firebase App Check only lets registered copies of the app use the AI.
    // While developing, the fix is a debug token, so point to the guide.
    return kDebugMode
        ? 'App Check blocked this device. Register a debug token (see README).'
        : 'This copy of the app could not be verified. Please install the '
              'latest version and try again.';
  }
  if (message.contains('overloaded') || message.contains('high demand')) {
    return 'The chef is very busy right now. Please try again in a minute.';
  }
  return 'The chef could not answer right now. Please try again.';
}
