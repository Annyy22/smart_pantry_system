import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/models/models.dart';
import 'culinary_tutorial_director.dart';
import '../utils/recipe_sanitizer.dart';

/// Structured result returned by the Edge Function. The scene specification
/// is also used by Flutter to select the matching action animation.
class CookingIllustrationResult {
  const CookingIllustrationResult({
    required this.imageBytes,
    required this.sceneSpecification,
  });

  final Uint8List imageBytes;
  final Map<String, dynamic> sceneSpecification;

  String get actionDescription =>
      (sceneSpecification['action'] ?? '').toString().trim();

  String get motionDescription {
    final value = sceneSpecification['motion'];
    if (value is List) {
      return value.whereType<String>().map((item) => item.trim())
          .where((item) => item.isNotEmpty).join(' · ');
    }
    return '';
  }

  double get motionAnchorX {
    final anchor = sceneSpecification['motion_anchor'];
    final value = anchor is Map ? anchor['x'] : null;
    return value is num ? value.toDouble().clamp(0.15, 0.85).toDouble() : 0.5;
  }

  double get motionAnchorY {
    final anchor = sceneSpecification['motion_anchor'];
    final value = anchor is Map ? anchor['y'] : null;
    return value is num ? value.toDouble().clamp(0.2, 0.82).toDouble() : 0.51;
  }

  String get utensilDescription {
    final value = sceneSpecification['utensils'];
    if (value is List) {
      return value.whereType<String>().map((item) => item.trim())
          .where((item) => item.isNotEmpty).join(', ');
    }
    return '';
  }

  String get ingredientDescription {
    final value = sceneSpecification['ingredients'];
    if (value is List) {
      return value.whereType<Map>().map((item) => (item['name'] ?? '').toString())
          .where((item) => item.trim().isNotEmpty).join(', ');
    }
    return '';
  }

  List<Map<String, String>> get ingredientStateChanges {
    final value = sceneSpecification['ingredients'];
    if (value is! List) return const <Map<String, String>>[];
    return value.whereType<Map>().map((item) {
      final name = (item['name'] ?? '').toString().trim();
      final state = (item['state'] ?? '').toString().trim();
      final quantity = (item['quantity'] ?? '').toString().trim();
      return <String, String>{
        'name': name,
        'state': state,
        if (quantity.isNotEmpty) 'quantity': quantity,
      };
    }).where((item) => item['name']!.isNotEmpty && item['state']!.isNotEmpty)
      .take(5).toList(growable: false);
  }

  String get startingFoodState =>
      (sceneSpecification['starting_state'] ?? '').toString().trim();

  String get endingFoodState =>
      (sceneSpecification['ending_state'] ?? '').toString().trim();

  String get completionCue =>
      (sceneSpecification['completion_cue'] ?? '').toString().trim();

  String get howTo =>
      (sceneSpecification['how_to'] ?? '').toString().trim();
}

/// Hybrid scene planner. Gemini Text enriches the recipe-specific scene when
/// configured; Flutter CustomPainter always draws the actual illustration.
/// A local rule-based scene is returned whenever the network or Gemini fails.
class HybridCookingIllustrationService {
  HybridCookingIllustrationService._();

  static final HybridCookingIllustrationService instance =
      HybridCookingIllustrationService._();

  final Map<String, CookingIllustrationResult> _memoryCache =
      <String, CookingIllustrationResult>{};
  final Map<String, Future<CookingIllustrationResult>> _pendingRequests =
      <String, Future<CookingIllustrationResult>>{};

  Future<CookingIllustrationResult> generate({
    required Recipe recipe,
    required int stepIndex,
    required String instruction,
    required CulinaryStepPlan plan,
  }) async {
    final key = '${recipe.id}:$stepIndex:${Object.hash(plan.visualDirection, instruction, recipe.ingredients.map((item) => '${item.name}:${item.quantity}:${item.unit}').join('|'))}';
    final cached = _memoryCache[key];
    if (cached != null) return cached;
    final pending = _pendingRequests[key];
    if (pending != null) return pending;
    final request = _generateUncached(
      recipe: recipe,
      stepIndex: stepIndex,
      instruction: instruction,
      plan: plan,
    );
    _pendingRequests[key] = request;
    try {
      return await request;
    } finally {
      _pendingRequests.remove(key);
    }
  }

  Future<CookingIllustrationResult> _generateUncached({
    required Recipe recipe,
    required int stepIndex,
    required String instruction,
    required CulinaryStepPlan plan,
  }) async {
    final cacheKey = '${recipe.id}:$stepIndex:${Object.hash(plan.visualDirection, instruction, recipe.ingredients.map((item) => '${item.name}:${item.quantity}:${item.unit}').join('|'))}';
    final cached = _memoryCache[cacheKey];
    if (cached != null) return cached;

    try {
      final response = await Supabase.instance.client.functions
          .invoke(
            'generate-cooking-illustration',
            body: {
              'recipeTitle': RecipeSanitizer.toEnglish(recipe.title, fallback: 'Home-Style Recipe'),
              'stepIndex': stepIndex,
              'stepCount': recipe.instructions.length,
              'instruction': RecipeSanitizer.toEnglish(instruction, fallback: plan.whatYouAreDoing),
              'method': plan.recipeProfile.methodLabel,
              'stage': plan.stageLabel,
              'foodState': plan.foodState,
              'howTo': plan.howTo,
              'visualDirection': plan.visualDirection,
              'tools': plan.tools,
              'ingredients': plan.ingredients.map((item) => {
                'name': RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient'),
                'quantity': item.quantity,
                'unit': item.unit,
                'preparation': RecipeSanitizer.toEnglish(item.note ?? '', fallback: ''),
              }).toList(),
              'previousStep': stepIndex > 0
                  ? RecipeSanitizer.toEnglish(recipe.instructions[stepIndex - 1], fallback: '')
                  : '',
              'nextStep': stepIndex + 1 < recipe.instructions.length
                  ? RecipeSanitizer.toEnglish(recipe.instructions[stepIndex + 1], fallback: '')
                  : '',
            },
          )
          .timeout(const Duration(seconds: 22));

      if (response.status < 200 || response.status >= 300 ||
          response.data is! Map) {
        throw StateError('Gemini scene planner returned HTTP ${response.status}.');
      }

      final data = Map<String, dynamic>.from(response.data as Map);
      final rawScene = data['sceneSpecification'];
      final scene = rawScene is Map
          ? Map<String, dynamic>.from(rawScene)
          : _localScene(plan, instruction);
      final result = CookingIllustrationResult(
        imageBytes: Uint8List(0),
        sceneSpecification: scene,
      );
      _memoryCache[cacheKey] = result;
      return result;
    } catch (error, stackTrace) {
      debugPrint('Gemini scene planner unavailable; using local painter plan: $error');
      debugPrintStack(stackTrace: stackTrace);
      final result = CookingIllustrationResult(
        imageBytes: Uint8List(0),
        sceneSpecification: _localScene(plan, instruction),
      );
      _memoryCache[cacheKey] = result;
      return result;
    }
  }


  Map<String, dynamic> _localScene(CulinaryStepPlan plan, String instruction) {
    return {
      'action': plan.technique,
      'how_to': plan.howTo,
      'utensils': plan.tools,
      'ingredients': plan.ingredients.map((item) => {
        'name': RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient'),
        'state': item.note?.trim().isNotEmpty == true ? RecipeSanitizer.toEnglish(item.note!, fallback: plan.foodState) : plan.foodState,
        'quantity': '${item.quantity} ${RecipeSanitizer.toEnglish(item.unit, fallback: '')}'.trim(),
      }).toList(),
      'cooking_method': plan.recipeProfile.methodLabel,
      'heat_level': 'As specified in the recipe',
      'environment': ['clean kitchen workspace', 'correct cookware visible'],
      'camera_angle': 'three-quarter bird-eye close-up',
      'starting_state': plan.ingredients.map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient')).join(', '),
      'motion': [RecipeSanitizer.toEnglish(instruction, fallback: plan.whatYouAreDoing)],
      'ending_state': plan.foodState,
      'completion_cue': plan.completionCue,
      'motion_anchor': {'x': 0.5, 'y': 0.51},
      'visual_prompt': plan.visualDirection,
    };
  }

  void clearCache() => _memoryCache.clear();
}
