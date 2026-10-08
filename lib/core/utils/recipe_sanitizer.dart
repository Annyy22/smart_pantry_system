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