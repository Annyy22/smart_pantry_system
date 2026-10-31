import 'dart:math' as math;

enum CookingAction {
  crackEgg,
  pound,
  season,
  fry,
  chop,
  mix,
  pour,
  boil,
  bake,
  steam,
  wash,
  serve,
  prepare,
}

class CookingActionDetector {
  static final _patterns = <CookingAction, String>{
    CookingAction.crackEgg: r'crack|break the egg|打入|磕.*蛋|打鸡蛋',
    CookingAction.pound: r'pound|crush.*(mortar|paste)|mortar|pestle|to a rough paste|捣碎|舂碎|捣成泥',
    CookingAction.wash: r'wash|rinse|洗净|清洗|冲洗|淘洗',
    CookingAction.chop: r'chop|slice|dice|cut|mince|peel|切|剁|去皮|削皮|拍碎',
    CookingAction.mix:
        r'mix|stir(?![ -]?fry)|whisk|beat|toss|fold|blend|knead|marinate|combine|strain|搅|拌|揉|腌|打散',
    CookingAction.pour: r'pour|add|drizzle|drain|倒入|加入|放入|沥干|加水|加油',
    CookingAction.season: r'season|sprinkle|调味|撒|加盐|加糖',
    CookingAction.fry: r'fry|scramble|sear|sauté|saute|grill|brown|炒|煎|炸|热锅|开火|翻面',
    CookingAction.boil: r'boil|simmer|blanch|煮|炖|焯|烧开|煲',
    CookingAction.bake: r'bake|roast|toast|microwave|oven|烤|烘|微波',
    CookingAction.steam: r'steam|蒸',
    CookingAction.serve: r'serve|plate|garnish|盛|装盘|出锅|关火',
    CookingAction.prepare: r'rest|wait|cool|soak|cover|静置|冷却|浸泡|盖上|等待|备用',
  };

  /// Keep every recognised action, in the order it occurs in the instruction.
  static List<CookingAction> detectAll(String instruction) {
    final matches = <(int, CookingAction)>[];
    for (final entry in _patterns.entries) {
      for (final match in RegExp(
        entry.value,
        caseSensitive: false,
      ).allMatches(instruction)) {
        // Negated optional advice must not become a positive instruction.
        final prefix = instruction.substring(
          math.max(0, match.start - 8),
          match.start,
        );
        if (RegExp(
          r'不要|无需|勿|do not|don.t',
          caseSensitive: false,
        ).hasMatch(prefix)) {
          continue;
        }
        matches.add((match.start, entry.key));
      }
    }
    matches.sort((a, b) => a.$1.compareTo(b.$1));
    final actions = <CookingAction>[];
    for (final match in matches) {
      if (actions.isEmpty || actions.last != match.$2) actions.add(match.$2);
    }
    return actions.isEmpty ? [CookingAction.prepare] : actions;
  }

  static CookingAction detect(String instruction) =>
      detectAll(instruction).first;

  /// Cycles through each recognised action in this instruction during the
  /// animation loop, instead of showing only the first verb in a multi-action
  /// recipe step (for example, add oil, stir-fry, then serve).
  static CookingAction actionAtProgress(String instruction, double progress) {
    final actions = detectAll(instruction);
    if (actions.length <= 1) return actions.first;
    final normalized = progress.clamp(0.0, 0.999999).toDouble();
    final index = (normalized * actions.length).floor();
    return actions[index.clamp(0, actions.length - 1).toInt()];
  }

  static String label(CookingAction action) => switch (action) {
    CookingAction.crackEgg => 'Crack and add the egg',
    CookingAction.pound => 'Pound garlic and chillies into a rough paste',
    CookingAction.season => 'Add seasoning',
    CookingAction.fry => 'Cook and change colour',
    CookingAction.chop => 'Chop the ingredient',
    CookingAction.mix => 'Stir and combine',
    CookingAction.pour => 'Pour the ingredient',
    CookingAction.boil => 'Boil or simmer',
    CookingAction.bake => 'Bake or roast',
    CookingAction.steam => 'Steam',
    CookingAction.wash => 'Wash or rinse',
    CookingAction.serve => 'Plate and serve',
    CookingAction.prepare => 'Prepare this step',
  };
}
