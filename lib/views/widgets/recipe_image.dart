import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays a recipe image without leaving empty image areas.
///
/// Source recipe photos are preferred. Recipes without a source photo fall
/// back to a representative ingredient photo, then to a local food placeholder
/// if the network image is unavailable.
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

  String? get _fallbackIngredient {
    final text = ([title, ...ingredientNames].join(' ')).toLowerCase();
    const aliases = <String, String>{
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
    for (final entry in aliases.entries) {
      if (text.contains(entry.key)) return entry.value;
    }
    return null;
  }

  String? get _sourceUrl {
    final value = imageUrl?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  String? get _fallbackUrl {
    final ingredient = _fallbackIngredient;
    if (ingredient == null) return null;
    return 'https://www.themealdb.com/images/ingredients/'
        '${Uri.encodeComponent(ingredient)}.png';
  }

  Widget _localFallback({bool loading = false}) => Container(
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
        child: loading
            ? const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.ramen_dining,
                    size: 54,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
      );

  Widget _fallbackImage() {
    final url = _fallbackUrl;
    if (url == null) return _localFallback();
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _localFallback(),
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _localFallback(loading: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sourceUrl = _sourceUrl;
    Widget image = sourceUrl == null
        ? _fallbackImage()
        : Image.network(
            sourceUrl,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _fallbackImage(),
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : _localFallback(loading: true),
          );

    final radius = borderRadius;
    if (radius != null) image = ClipRRect(borderRadius: radius, child: image);
    return SizedBox(width: width, height: height, child: image);
  }
}
