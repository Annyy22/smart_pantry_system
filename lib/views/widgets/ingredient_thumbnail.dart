import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays a food thumbnail inferred from the ingredient name.
///
/// TheMealDB exposes ingredient PNGs by ingredient name and does not require an
/// API key. If a name is not available (or the device is offline), the widget
/// falls back to a clean food icon so the layout never breaks.
class IngredientThumbnail extends StatelessWidget {
  const IngredientThumbnail({
    required this.name,
    this.size = 54,
    this.borderRadius = 16,
    super.key,
  });

  final String name;
  final double size;
  final double borderRadius;

  String get _imageName {
    final value = name.trim().toLowerCase();

    const aliases = <String, String>{
      'chicken breast': 'Chicken',
      'chicken thigh': 'Chicken',
      'chicken': 'Chicken',
      'beef': 'Beef',
      'pork': 'Pork',
      'salmon': 'Salmon',
      'fish': 'White Fish',
      'egg': 'Eggs',
      'eggs': 'Eggs',
      'tomato': 'Tomatoes',
      'tomatoes': 'Tomatoes',
      'potato': 'Potatoes',
      'potatoes': 'Potatoes',
      'onion': 'Onion',
      'garlic': 'Garlic',
      'ginger': 'Ginger',
      'carrot': 'Carrots',
      'carrots': 'Carrots',
      'spinach': 'Spinach',
      'cabbage': 'Cabbage',
      'broccoli': 'Broccoli',
      'mushroom': 'Mushrooms',
      'mushrooms': 'Mushrooms',
      'rice': 'Rice',
      'pasta': 'Pasta',
      'tofu': 'Tofu',
      'milk': 'Milk',
      'butter': 'Butter',
      'cheese': 'Cheese',
      'flour': 'Flour',
      'sugar': 'Sugar',
      'apple': 'Apples',
      'banana': 'Banana',
      'orange': 'Orange',
      'lemon': 'Lemon',
      'lime': 'Lime',
    };

    for (final entry in aliases.entries) {
      if (value == entry.key || value.contains(entry.key)) return entry.value;
    }

    if (value.isEmpty) return 'Mixed Spice';
    return value
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  String get _url =>
      'https://www.themealdb.com/images/ingredients/${Uri.encodeComponent(_imageName)}-Small.png';

  Widget _fallback() => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.peach,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: const Icon(
          Icons.restaurant_outlined,
          color: AppColors.primary,
        ),
      );

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(
          width: size,
          height: size,
          child: Image.network(
            _url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _fallback(),
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : Container(
                    color: AppColors.peach.withValues(alpha: .55),
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: size * .32,
                      height: size * .32,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
          ),
        ),
      );
}
