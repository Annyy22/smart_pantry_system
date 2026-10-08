class RecipeSanitizer {
  static final RegExp _chineseRegExp = RegExp(r'[\u4e00-\u9fa5]');

  static bool containsChinese(String text) => _chineseRegExp.hasMatch(text);

  static String sanitizeText(String text) {
    if (text.trim().isEmpty) return '';

    var result = text
        .replaceAll(RegExp(r'!\\[[^\\]]*\\]\\([^)]*\\)'), '')
        .replaceAll(RegExp(r'\\[([^\\]]+)\\]\\([^)]*\\)'), r'\\$1')
        .replaceAll(RegExp(r'#{1,6}\\s*'), '')
        .replaceAll(RegExp(r'\\*\\*([^*]+)\\*\\*'), r'\\$1')
        .replaceAll(RegExp(r'\\*([^*]+)\\*'), r'\\$1')
        .replaceAll(RegExp(r'^[-*>]\\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\\s+'), ' ')
        .trim();

    if (!containsChinese(result)) return result;
    final Map<String, String> translations = {
      '这是一道融合泰式风味的家常海鲜菜':
          'A delicious home-style seafood dish featuring rich curry and tender crab.',
      '家常菜': 'Classic Home Cooking',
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
      '小米辣': 'Birds Eye Chili',
      '青辣椒': 'Green Chili',
      '香菜': 'Cilantro',
      '香菜叶': 'Cilantro Leaves',
      '面粉': 'Flour',
      '淀粉': 'Starch',
      '黄油': 'Butter',
      '牛奶': 'Milk',
      '白胡椒粉': 'White Pepper',
      '黑胡椒粉': 'Black Pepper',
      '孜然籽': 'Cumin Seeds',
      '姜黄粉': 'Turmeric Powder',
      '咖喱块': 'Curry Block',
      '清蒸': 'Steamed',
      '红烧': 'Red-Braised',
      '小火': 'low heat',
      '大火': 'high heat',
      '中火': 'medium heat',
      '出锅': 'serve on a plate',
      '装盘': 'plate up',
      '翻炒': 'stir-fry',
      '洗净': 'wash clean',
      '切块': 'cut into pieces',
      '切片': 'slice',
      '切丝': 'shred',
      '备用': 'set aside',
      '倒入': 'pour in',
      '加入': 'add',
      '放入': 'put in',
      '热锅': 'heat pan',
      '加油': 'add oil',
      '调味': 'season to taste',
      '加盐': 'add salt',
      '加糖': 'add sugar',
      '分钟': 'minutes',
      '秒': 'seconds',
      '克': 'g',
      '毫升': 'ml',
      '适量': 'to taste',
      '少许': 'a pinch',
    };

    translations.forEach((key, value) {
      result = result.replaceAll(key, value);
    });

    if (containsChinese(result)) {
      result = result
          .replaceAll(_chineseRegExp, ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    return result.isEmpty
        ? 'Home-cooked recipe with fresh ingredients.'
        : result;
  }

  static String sanitizeTitle(String title) {
    if (!containsChinese(title)) return title;
    final Map<String, String> titleMap = {
      '咖喱炒蟹': 'Curry Crab',
      '响油鳝丝': 'Sizzling Shredded Eel',
      '小龙虾': 'Crayfish',
      '干煎阿根廷红虾': 'Pan-Fried Red Shrimp',
      '微波葱姜黑鳕鱼': 'Microwave Cod with Ginger',
      '水煮鱼': 'Sichuan Fish in Chili Broth',
      '油焖大虾': 'Braised Prawns',
      '烤鱼': 'Grilled Fish',
      '清蒸生蚝': 'Steamed Oysters',
      '清蒸鲈鱼': 'Steamed Sea Bass',
      '白灼虾': 'Poached Shrimp',
      '糖醋鲤鱼': 'Sweet and Sour Fish',
      '红烧鱼': 'Red-Braised Fish',
      '红烧鱼头': 'Braised Fish Head',
      '红烧鲤鱼': 'Red-Braised Carp',
      '肉蟹煲': 'Crab Casserole',
      '蒜蓉虾': 'Garlic Shrimp',
      '蒜香黄油虾': 'Garlic Butter Shrimp',
      '番茄炒蛋': 'Tomato Scrambled Eggs',
      '麻婆豆腐': 'Mapo Tofu',
      '宫保鸡丁': 'Kung Pao Chicken',
      '回锅肉': 'Twice-Cooked Pork',
      '鱼香肉丝': 'Yuxiang Shredded Pork',
      '青椒炒肉': 'Pork Stir-Fry with Bell Peppers',
      '土豆丝': 'Shredded Potato Stir-Fry',
      '炒饭': 'Fried Rice',
      '炒面': 'Stir-Fried Noodles',
    };

    for (final entry in titleMap.entries) {
      if (title.contains(entry.key)) return entry.value;
    }

    final cleaned = title.replaceAll(_chineseRegExp, '').trim();
    return cleaned.isEmpty ? 'Delicious Home Recipe' : cleaned;
  }

  static String sanitizeIngredientName(String name) {
    if (!containsChinese(name)) return name;

    final Map<String, String> map = {
      '鸡蛋': 'Egg',
      '蛋': 'Egg',
      '番茄': 'Tomato',
      '西红柿': 'Tomato',
      '土豆': 'Potato',
      '马铃薯': 'Potato',
      '白菜': 'Cabbage',
      '大白菜': 'Chinese Cabbage',
      '鸡肉': 'Chicken',
      '鸡': 'Chicken',
      '猪肉': 'Pork',
      '猪': 'Pork',
      '牛肉': 'Beef',
      '牛': 'Beef',
      '羊肉': 'Lamb',
      '鸭肉': 'Duck',
      '鸭': 'Duck',
      '鱼': 'Fish',
      '鲈鱼': 'Sea Bass',
      '鳕鱼': 'Cod',
      '虾': 'Shrimp',
      '大虾': 'Prawns',
      '蟹': 'Crab',
      '螃蟹': 'Crab',
      '豆腐': 'Tofu',
      '葱': 'Green Onion',
      '小葱': 'Green Onion',
      '姜': 'Ginger',
      '生姜': 'Ginger',
      '蒜': 'Garlic',
      '大蒜': 'Garlic',
      '盐': 'Salt',
      '糖': 'Sugar',
      '白糖': 'Sugar',
      '酱油': 'Soy Sauce',
      '生抽': 'Light Soy Sauce',
      '老抽': 'Dark Soy Sauce',
      '醋': 'Vinegar',
      '料酒': 'Cooking Wine',
      '蚝油': 'Oyster Sauce',
      '芝麻油': 'Sesame Oil',
      '食用油': 'Cooking Oil',
      '植物油': 'Vegetable Oil',
      '水': 'Water',
      '米饭': 'Rice',
      '大米': 'Rice',
      '面条': 'Noodles',
      '辣椒': 'Chili Pepper',
      '青椒': 'Bell Pepper',
      '胡萝卜': 'Carrot',
      '洋葱': 'Onion',
      '黄瓜': 'Cucumber',
      '茄子': 'Eggplant',
      '蘑菇': 'Mushroom',
      '花菜': 'Cauliflower',
      '西兰花': 'Broccoli',
    };

    for (final entry in map.entries) {
      if (name.contains(entry.key)) return entry.value;
    }

    final cleaned = name.replaceAll(_chineseRegExp, '').trim();
    return cleaned.isEmpty ? 'Ingredient' : cleaned;
  }

  static String sanitizeDescription(String description, String title) {
    if (description.trim().isEmpty) {
      return 'Tasty and wholesome $title recipe prepared with fresh ingredients and balanced flavors.';
    }

    final cleaned = sanitizeText(description);
    if (cleaned.isNotEmpty && !containsChinese(cleaned)) return cleaned;

    return 'Tasty and wholesome $title recipe prepared with fresh ingredients and balanced flavors.';
  }

  static List<String> sanitizeInstructions(List<String> instructions) {
    final result = <String>[];
    for (var i = 0; i < instructions.length; i++) {
      final step = sanitizeText(instructions[i]);
      if (step.isEmpty) continue;
      if (containsChinese(step)) {
        final sanitized = sanitizeText(step);
        if (sanitized.length > 5 && !containsChinese(sanitized)) {
          result.add(sanitized);
        } else {
          if (i == 0) {
            result.add('Wash and slice all required ingredients.');
          } else if (i == instructions.length - 1) {
            result.add('Season well, plate up, and serve warm.');
          } else {
            result.add(
              'Heat cooking oil in a pan over medium heat and stir-fry ingredients thoroughly.',
            );
          }
        }
      } else {
        result.add(step);
      }
    }
    return result.isEmpty
        ? [
            'Wash ingredients and prepare pan.',
            'Cook thoroughly over medium heat.',
            'Season to taste and serve warm.',
          ]
        : result;
  }
}