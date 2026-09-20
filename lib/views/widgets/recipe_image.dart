import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays a recipe image without leaving empty image areas.
///
/// The recipe's own image is preferred. If that URL is missing or fails,
/// representative ingredient images are tried in order before a local food
/// placeholder is shown. This keeps recipe cards and details usable even when
/// imported datasets contain blank or stale image URLs.
class RecipeImage extends StatelessWidget {
  const RecipeImage({
    required this.title,
    this.imageUrl,
    this.ingredientNames = const [],
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    super.key,
  });

  final String title;
  final String? imageUrl;
  final Iterable<String> ingredientNames;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  static const _aliases = <String, String>{
    'chicken': 'Chicken',
    'duck': 'Duck',
    'beef': 'Beef',
    'steak': 'Beef',
    'pork': 'Pork',
    'lamb': 'Lamb',
    'mutton': 'Lamb',
    'salmon': 'Salmon',
    'tuna': 'Tuna',
    'fish': 'White Fish',
    'shrimp': 'Prawns',
    'prawn': 'Prawns',
    'crab': 'Crab',
    'lobster': 'Lobster',
    'egg': 'Eggs',
    'tofu': 'Tofu',
    'tomato': 'Tomatoes',
    'potato': 'Potatoes',
    'cabbage': 'Cabbage',
    'broccoli': 'Broccoli',
    'cauliflower': 'Cauliflower',
    'mushroom': 'Mushrooms',
    'spinach': 'Spinach',
    'carrot': 'Carrots',
    'onion': 'Onion',
    'garlic': 'Garlic',
    'ginger': 'Ginger',
    'corn': 'Sweetcorn',
    'rice': 'Rice',
    'noodle': 'Noodles',
    'pasta': 'Pasta',
    'bread': 'Bread',
    'toast': 'Bread',
    'milk': 'Milk',
    'cheese': 'Cheese',
    'butter': 'Butter',
    'banana': 'Banana',
    'apple': 'Apples',
    'orange': 'Orange',
    'lemon': 'Lemon',
    'lime': 'Lime',
    '鸡': 'Chicken',
    '鸭': 'Duck',
    '牛': 'Beef',
    '猪': 'Pork',
    '鱼': 'White Fish',
    '虾': 'Prawns',
    '蛋': 'Eggs',
    '豆腐': 'Tofu',
    '番茄': 'Tomatoes',
    '西红柿': 'Tomatoes',
    '土豆': 'Potatoes',
    '白菜': 'Cabbage',
    '花菜': 'Cauliflower',
    '蘑菇': 'Mushrooms',
    '米': 'Rice',
    '面': 'Noodles',
  };

  String? get _sourceUrl {
    final value = imageUrl?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('//')) return 'https:$value';

    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority) return null;
    if (uri.scheme == 'https') return value;
    if (uri.scheme == 'http') {
      return uri.replace(scheme: 'https').toString();
    }
    return null;
  }

  String _ingredientUrl(String ingredient) =>
      'https://www.themealdb.com/images/ingredients/'
      '${Uri.encodeComponent(ingredient)}.png';

  String? _genericIngredientName(String raw) {
    var value = raw
        .replaceAll(RegExp(r'\\([^)]*\\)'), ' ')
        .replaceAll(RegExp(r'^[\\d\\s./¼½¾⅓⅔⅛⅜⅝⅞-]+'), ' ')
        .replaceAll(
          RegExp(
            r'\\b(?:cups?|tablespoons?|tbsp|teaspoons?|tsp|grams?|g|kilograms?|kg|millilit(?:er|re)s?|ml|lit(?:er|re)s?|l|ounces?|oz|pounds?|lbs?|pieces?|cloves?|cans?|packages?|bunch(?:es)?|large|small|medium|fresh|frozen|dried|chopped|minced|sliced|diced)\\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\\s+'), ' ')
        .trim();

    if (value.contains(',')) value = value.split(',').first.trim();
    if (value.toLowerCase().startsWith('of ')) value = value.substring(3);
    if (value.isEmpty || value.length > 40) return null;

    final words = value.split(' ').where((part) => part.isNotEmpty).toList();
    if (words.isEmpty || words.length > 4) return null;
    return words
        .map(
          (part) => part.length == 1
              ? part.toUpperCase()
              : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  List<String> get _fallbackUrls {
    final urls = <String>[];
    final seenIngredients = <String>{};
    final searchable = [title, ...ingredientNames].join(' ').toLowerCase();

    for (final entry in _aliases.entries) {
      if (searchable.contains(entry.key) &&
          seenIngredients.add(entry.value.toLowerCase())) {
        urls.add(_ingredientUrl(entry.value));
      }
    }

    // Imported recipes often contain usable ingredient text even when the
    // recipe photo itself is absent. Try a few cleaned ingredient names after
    // the known aliases; invalid names simply fall through to the next image.
    for (final raw in ingredientNames.take(4)) {
      final candidate = _genericIngredientName(raw);
      if (candidate != null &&
          seenIngredients.add(candidate.toLowerCase())) {
        urls.add(_ingredientUrl(candidate));
      }
    }
    return urls;
  }

  Widget _localFallback() => Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFE5D4), Color(0xFFFFF5ED)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Icon(
          Icons.ramen_dining,
          size: 54,
          color: AppColors.primary,
        ),
      );

  Widget _networkChain(List<String> urls, int index) {
    if (index >= urls.length) return _localFallback();

    return Image.network(
      urls[index],
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _networkChain(urls, index + 1),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : Stack(
              fit: StackFit.expand,
              children: [
                _localFallback(),
                Opacity(opacity: .01, child: child),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = <String>[
      if (_sourceUrl != null) _sourceUrl!,
      ..._fallbackUrls,
    ];

    Widget image = _networkChain(urls, 0);
    final radius = borderRadius;
    if (radius != null) {
      image = ClipRRect(borderRadius: radius, child: image);
    }

    return SizedBox(width: width, height: height, child: image);
  }
}
