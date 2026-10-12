import 'package:flutter_test/flutter_test.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/views/recipes/cooking_guide_screen.dart';

void main() {
  test('Quantity notes retain every line without including cooking steps', () {
    final recipe = Recipe.fromJson({
      'id': 'source',
      'title': '菜',
      'instructions': [],
      'nutritional_info': {
        'source_text': '# 菜\n## 计算\n1 portion\n* Eggs 2\n* Salt to taste\n## 操作\n炒蛋',
      },
    });
    expect(recipe.quantityNotes, '1 portion \$1 Salt to taste');
  });
  test('Chinese compound instructions retain ordered cooking actions', () {
    expect(CookingActionDetector.detectAll('洗净西红柿，切块，加入锅中翻炒，盛盘'), [
      CookingAction.wash,
      CookingAction.chop,
      CookingAction.pour,
      CookingAction.fry,
      CookingAction.serve,
    ]);
  });
  test('Seasoning nouns do not hide the actual cooking action', () {
    expect(CookingActionDetector.detect('Chop the pepper'), CookingAction.chop);
  });
  test('Negated washing is not animated as washing', () {
    expect(CookingActionDetector.detectAll('不要洗锅'), [CookingAction.prepare]);
  });
  test('Unrecognised actions still have preparation guidance', () {
    expect(CookingActionDetector.detectAll('检查材料'), [CookingAction.prepare]);
  });
  test('Missing time remains unknown and source step stays complete', () {
    final recipe = Recipe.fromJson({
      'id': 'example',
      'title': '家常菜',
      'dataset_source': 'howtocook',
      'instructions': ['Wash thoroughly', 'Cut into pieces', 'Stir-fry', 'Serve'],
      'cook_time': null,
    });
    expect(recipe.hasKnownTime, false);
    expect(recipe.timeLabel, 'Time not specified');
    expect(recipe.instructions, ['Wash thoroughly', 'Cut into pieces', 'Stir-fry', 'Serve']);
  });
  test('Explicit total time is displayed', () {
    final recipe = Recipe.fromJson({
      'id': 'example',
      'title': '炒蛋',
      'instructions': [],
      'cook_time': 15,
    });
    expect(recipe.timeLabel, '15 min');
  });
  test('Profile serialisation preserves avatar and other preferences', () {
    final profile = Profile(
      id: 'user',
      avatarUrl: 'https://example.com/avatar.jpg',
      preferences: const {'bio': 'Home cook', 'existing_setting': true},
    );
    expect(profile.toJson()['avatar_url'], profile.avatarUrl);
    expect((profile.toJson()['preferences'] as Map)['existing_setting'], true);
  });
}
