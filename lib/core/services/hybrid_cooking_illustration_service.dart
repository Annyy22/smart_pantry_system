import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/models/models.dart';
import 'culinary_tutorial_director.dart';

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
}

/// Hybrid illustration provider:
/// Requests a recipe/step-specific illustration from the Supabase Edge
/// Function. No local painter fallback is used: an unverified illustration
/// is reported to the screen instead of being represented as a valid guide.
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
              'recipeTitle': recipe.title,
              'stepIndex': stepIndex,
              'stepCount': recipe.instructions.length,
              'instruction': instruction,
              'method': plan.recipeProfile.methodLabel,
              'stage': plan.stageLabel,
              'foodState': plan.foodState,
              'visualDirection': plan.visualDirection,
              'tools': plan.tools,
              'ingredients': plan.ingredients.map((item) => {
                'name': item.name,
                'quantity': item.quantity,
                'unit': item.unit,
                'preparation': item.note ?? '',
              }).toList(),
              'previousStep': stepIndex > 0
                  ? recipe.instructions[stepIndex - 1]
                  : '',
              'nextStep': stepIndex + 1 < recipe.instructions.length
                  ? recipe.instructions[stepIndex + 1]
                  : '',
              'allInstructions': recipe.instructions,
            },
          )
          .timeout(const Duration(seconds: 140));

      if (response.status < 200 || response.status >= 300 ||
          response.data is! Map) {
        throw StateError(
          'Cooking illustration Edge Function returned HTTP ${response.status}: ${response.data}',
        );
      }

      final data = Map<String, dynamic>.from(response.data as Map);
      final encoded = data['imageBase64'];
      if (encoded is! String || encoded.isEmpty) {
        throw StateError(
          'Cooking illustration response did not contain imageBase64. '
          'Response keys: ${data.keys.join(', ')}',
        );
      }

      final bytes = base64Decode(encoded);
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw StateError(
          'Cooking illustration image has an invalid size: ${bytes.length} bytes.',
        );
      }
      final quality = data['qualityCheck'];
      if (quality is! Map || quality['passed'] != true) {
        throw StateError('The generated illustration did not pass visual quality checks: $quality');
      }
      final rawScene = data['sceneSpecification'];
      final scene = rawScene is Map
          ? Map<String, dynamic>.from(rawScene)
          : <String, dynamic>{};
      if ((scene['action'] ?? '').toString().trim().isEmpty) {
        debugPrint(
          'Cooking illustration returned an image without a scene action. '
          'Scene keys: ${scene.keys.join(', ')}',
        );
      } else {
        debugPrint(
          'Cooking illustration ready: action=${scene['action']}; '
          'motion=${(scene['motion'] is List ? (scene['motion'] as List).join(' | ') : '')}',
        );
      }
      final result = CookingIllustrationResult(
        imageBytes: bytes,
        sceneSpecification: scene,
      );
      _memoryCache[cacheKey] = result;
      return result;
    } catch (error, stackTrace) {
      // Do not disguise AI failure as a valid local animation.
      debugPrint('Cooking illustration request failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  void clearCache() => _memoryCache.clear();
}
