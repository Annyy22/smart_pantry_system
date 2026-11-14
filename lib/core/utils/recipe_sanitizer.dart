class RecipeSanitizer {
  static final RegExp _chineseRegExp = RegExp(r'[\u4e00-\u9fa5]');

  static bool containsChinese(String text) => _chineseRegExp.hasMatch(text);

  /// Returns English display text. If a source phrase contains Chinese that
  /// is not fully covered by the local glossary, use the supplied English
  /// fallback rather than showing a mixed-language or half-translated string.
  static String toEnglish(String text, {required String fallback}) {
    var result = text
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1')
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1')
        .replaceAll(RegExp(r'\*([^*]+)\*'), r'$1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (!containsChinese(result)) {
      return result.isEmpty ? fallback : result;
    }

    final keys = _translations.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      result = result.replaceAll(key, ' ${_translations[key]!} ');
    }

    if (containsChinese(result)) return fallback;
    result = result.replaceAll(RegExp(r'\s+'), ' ').trim();
    return result.isEmpty ? fallback : result;
  }

  static const Map<String, String> _translations = {
    '准备所有食材': 'Prepare all the ingredients',
    '准备食材': 'Prepare the ingredients',
    '鸡蛋打散备用': 'Beat the eggs and set them aside',
    '鸡蛋打散': 'Beat the eggs',
    '番茄洗净切块': 'Wash the tomatoes and cut them into chunks',
    '番茄切块': 'Cut the tomatoes into chunks',
    '蒜切末': 'Mince the garlic',
    '葱切段': 'Cut the spring onion into sections',
    '葱切葱花': 'Finely chop the spring onion',
    '热锅凉油': 'Heat the pan, then add the oil',
    '热锅': 'Heat the pan',
    '油热后': 'Once the oil is hot',
    '倒入鸡蛋液': 'Pour in the beaten eggs',
    '炒至凝固': 'Scramble until just set',
    '盛出备用': 'Transfer to a plate and set aside',
    '加入番茄': 'Add the tomatoes',
    '炒出汁': 'Cook until the tomatoes release their juices',
    '加入鸡蛋': 'Add the eggs',
    '翻炒均匀': 'Stir-fry until evenly combined',
    '加盐调味': 'Season with salt',
    '加盐': 'Add salt',
    '加糖': 'Add sugar',
    '装盘即可': 'Transfer to a serving plate',
    '大火煮开': 'Bring to a boil over high heat',
    '煎至两面金黄': 'Pan-fry until golden on both sides',
    '搅拌均匀': 'Stir until evenly combined',
    '洗净切块': 'Wash and cut into chunks',
    '小火炖煮': 'Simmer over low heat',
    '放入锅中': 'Add to the pan',
    '切成薄片': 'Slice thinly',
    '切成小块': 'Cut into small pieces',
    '切成丁': 'Dice',
    '切成片': 'Slice',
    '切成丝': 'Cut into thin strips',
    '切碎': 'Finely chop',
    '洗干净': 'Wash thoroughly',
    '洗净': 'Wash thoroughly',
    '加入': 'Add',
    '放入': 'Place',
    '倒入': 'Pour in',
    '翻炒': 'Stir-fry',
    '炒香': 'Stir-fry until fragrant',
    '煮沸': 'Bring to a boil',
    '炖煮': 'Simmer',
    '搅拌': 'Stir',
    '腌制': 'Marinate',
    '调味': 'Season',
    '撒上': 'Sprinkle over',
    '出锅': 'Remove from the pan',
    '装盘': 'Plate the dish',
    '最后': 'Finally',
    '然后': 'Then',
    '直到': 'until',
    '食材': 'ingredients',
    '材料': 'ingredients',
    '清水': 'water',
    '少许': 'a little',
    '均匀': 'evenly',
    '即可': 'until done',
    '锅中': 'in the pan',
    '这是一道融合泰式风味的家常海鲜菜':
        'A home-style seafood dish with Thai-inspired flavours.',
    '家常菜': 'Home-Style Chinese Cooking',
    '川菜': 'Sichuan Cuisine',
    '粤菜': 'Cantonese Cuisine',
    '泰式': 'Thai Style',
    '海鲜': 'Seafood',
    '鸡翅': 'Chicken Wings',
    '扬州炒饭': 'Yangzhou Fried Rice',
    '揚州炒飯': 'Yangzhou Fried Rice',
    '扬州炒飯': 'Yangzhou Fried Rice',
    '揚州炒饭': 'Yangzhou Fried Rice',
    '番茄炒蛋': 'Tomato and Egg Stir-Fry',
    '鸡胸肉': 'Chicken Breast',
    '鸡蛋': 'Eggs',
    '蛋黄': 'Egg Yolk',
    '蛋白': 'Egg White',
    '葱花': 'Chopped Spring Onion',
    '白胡椒': 'White Pepper',
    '黑胡椒': 'Black Pepper',
    '胡椒粉': 'Ground Pepper',
    '白糖': 'White Sugar',
    '醋': 'Vinegar',
    '香菇': 'Shiitake Mushroom',
    '蘑菇': 'Mushroom',
    '青豆': 'Green Peas',
    '玉米': 'Corn',
    '黄瓜': 'Cucumber',
    '生抽': 'Light Soy Sauce',
    '老抽': 'Dark Soy Sauce',
    '淀粉': 'Starch',
    '面粉': 'Flour',
    '牛奶': 'Milk',
    '黄油': 'Butter',
    '芝麻油': 'Sesame Oil',
    '毫升': 'ml',
    '公升': 'L',
    '克': 'g',
    '公斤': 'kg',
    '大匙': 'tbsp',
    '汤匙': 'tbsp',
    '小匙': 'tsp',
    '茶匙': 'tsp',
    '杯': 'cup',
    '个': 'pcs',
    '片': 'slices',
    '瓣': 'cloves',
    '根': 'stalks',
    '颗': 'pieces',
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
      result = result.replaceAll(key, ' ${_translations[key]!} ');
    }
    return result
        .replaceAll(_chineseRegExp, '')
        .replaceAll(RegExp(r'\s+'), ' ')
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
