class RecipeSanitizer {
  static final RegExp _chineseRegExp = RegExp(r'[\u4e00-\u9fa5]');

  static bool containsChinese(String text) => _chineseRegExp.hasMatch(text);

  static const Map<String, String> _translations = {
    '这是一道融合泰式风味的家常海鲜菜':
        'A home-style seafood dish with Thai-inspired flavours.',
    '家常菜': 'Home-Style Chinese Cooking',
    '川菜': 'Sichuan Cuisine',
    '粤菜': 'Cantonese Cuisine',
    '泰式': 'Thai Style',
    '海鲜': 'Seafood',
    '鸡翅': 'Chicken Wings',
    '鸡蛋': 'Egg',
    '牛腩': 'Beef Brisket',
    '肥牛': 'Beef Slices',
    '排骨': 'Pork Ribs',
    '青花椒': 'Green Sichuan Peppercorn',
    '花椒': 'Sichuan Peppercorn',
    '八角': 'Star Anise',
    '桂皮': 'Cinnamon Stick',
    '香叶': 'Bay Leaf',
    '小米辣': 'Bird’s Eye Chili',
    '青辣椒': 'Green Chili',
    '香菜': 'Cilantro',
    '葱': 'Spring Onion',
    '姜': 'Ginger',
    '蒜': 'Garlic',
    '辣椒': 'Chili',
    '土豆': 'Potato',
    '番茄': 'Tomato',
    '西红柿': 'Tomato',
    '胡萝卜': 'Carrot',
    '洋葱': 'Onion',
    '鸡肉': 'Chicken',
    '牛肉': 'Beef',
    '猪肉': 'Pork',
    '鱼': 'Fish',
    '虾': 'Shrimp',
    '米饭': 'Rice',
    '面条': 'Noodles',
    '盐': 'Salt',
    '糖': 'Sugar',
    '酱油': 'Soy Sauce',
    '料酒': 'Cooking Wine',
    '食用油': 'Cooking Oil',
    '分钟': 'minutes',
    '大火': 'high heat',
    '小火': 'low heat',
    '中火': 'medium heat',
    '备用': 'set aside',
    '适量': 'to taste',
  };

  static String sanitizeText(String text) {
    var result = text
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1')
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1')
        .replaceAll(RegExp(r'\*([^*]+)\*'), r'$1')
        .replaceAll(RegExp(r'^[-*>]\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (!containsChinese(result)) return result;

    final keys = _translations.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      result = result.replaceAll(key, _translations[key]!);
    }
    return result
        .replaceAll(_chineseRegExp, '')
        .replaceAll(RegExp(r'\\s+'), ' ')
        .trim();
  }

  static String sanitizeTitle(String title) {
    final result = sanitizeText(title).replaceAll(_chineseRegExp, '').trim();
    if (result.isNotEmpty) return result;
    return 'Home-Style Chinese Recipe';
  }

  static String sanitizeDescription(String description, String title) {
    final cleaned = sanitizeText(description)
        .replaceAll(_chineseRegExp, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isNotEmpty) return cleaned;
    if (description.trim().isEmpty) {
      return 'A home-style recipe made with everyday ingredients.';
    }
    return 'A home-style dish with simple, comforting flavours.';
  }

  static List<String> sanitizeInstructions(List<String> instructions) {
    return instructions
        .map((step) => sanitizeText(step).replaceAll(_chineseRegExp, '').trim())
        .where((step) => step.isNotEmpty)
        .toList();
  }

  static String sanitizeIngredientName(String name) {
    final cleaned = sanitizeText(name)
        .replaceAll(_chineseRegExp, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isNotEmpty ? cleaned : 'Ingredient';
  }
}
