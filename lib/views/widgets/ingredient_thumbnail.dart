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
    final value = name.trim().toLowerCase().replaceAll(RegExp(r'[_-]+'), ' ');

    // Map descriptive recipe phrases to the canonical ingredient image name.
    // Match the most specific phrases first so e.g. "red onion rings" does
    // not accidentally resolve to a generic onion image.
    const aliases = <String, String>{
      'whole frozen berries': 'Frozen Berries',
      'frozen berries': 'Frozen Berries',
      'berries': 'Berries',
      'cream optional': 'Cream',
      'optional cream': 'Cream',
      'cream': 'Cream',
      'ripe avocado': 'Avocado',
      'avocado ripe': 'Avocado',
      'avocado': 'Avocado',
      'jalapeno seeds removed': 'Jalapeno',
      'jalapeno': 'Jalapeno',
      'jalapeño seeds removed': 'Jalapeno',
      'jalapeño': 'Jalapeno',
      'coriander leaves': 'Coriander',
      'fresh coriander': 'Coriander',
      'coriander': 'Coriander',
      'salt to taste': 'Salt',
      'to taste salt': 'Salt',
      'salt': 'Salt',
      'breadcrumb': 'Breadcrumbs',
      'breadcrumbs': 'Breadcrumbs',
      'bread crumb': 'Breadcrumbs',
      'bread crumbs': 'Breadcrumbs',
      'crab meat': 'Crabmeat',
      'crabmeat': 'Crabmeat',
      'mixed vegetable': 'Mixed Vegetables',
      'mixed vegetables': 'Mixed Vegetables',
      'green pepper': 'Green Pepper',
      'bell pepper': 'Green Pepper',
      'capsicum': 'Green Pepper',
      'red onion': 'Red Onion',
      'spring onion': 'Spring Onions',
      'green onion': 'Spring Onions',
      'kalamata olives': 'Olives',
      'black olives': 'Black Olives',
      'olive oil': 'Olive Oil',
      'feta': 'Feta Cheese',
      'feta cheese': 'Feta Cheese',
      'flat-leaf parsley finely chopped': 'Parsley',
      'flat leaf parsley': 'Parsley',
      'flat-leaf parsley': 'Parsley',
      'fresh parsley': 'Parsley',
      'parsley': 'Parsley',
      'dried oregano': 'Oregano',
      'oregano': 'Oregano',
      'chilli flakes': 'Chili Flakes',
      'chili flakes': 'Chili Flakes',
      'red chilli flakes': 'Chili Flakes',
      'red chili flakes': 'Chili Flakes',
      'warm water': 'Water',
      'water': 'Water',
      'red wine vinegar': 'Red Wine Vinegar',
      'white wine vinegar': 'White Wine Vinegar',
      'rice vinegar': 'Rice Vinegar',
      'vinegar': 'Vinegar',
      'ripe tomatoes': 'Tomatoes',
      'tomato': 'Tomatoes',
      'cucumber': 'Cucumber',
      'chicken breast': 'Chicken',
      'chicken thigh': 'Chicken',
      'chicken': 'Chicken',
      'beef': 'Beef',
      'pork': 'Pork',
      'salmon': 'Salmon',
      'fish': 'White Fish',
      'egg': 'Eggs',
      'eggs': 'Eggs',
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

  String get _fallbackEmoji {
    final value = name.toLowerCase();
    if (value.contains('frozen berries') || value.contains('berries')) return '🫐';
    if (value.contains('parsley') || value.contains('oregano') ||
        value.contains('herb') || value.contains('thyme') ||
        value.contains('rosemary') || value.contains('basil')) return '🌿';
    if (value.contains('chilli') || value.contains('chili') ||
        value.contains('pepper flakes') || value.contains('paprika')) return '🌶️';
    if (value.contains('vinegar')) return '🍶';
    if (value.contains('water')) return '💧';
    if (value.contains('cream')) return '🥛';
    if (value.contains('avocado')) return '🥑';
    if (value.contains('jalapeno') || value.contains('jalapeño')) return '🌶️';
    if (value.contains('coriander') || value.contains('cilantro')) return '🌿';
    if (value.contains('salt')) return '🧂';
    if (value.contains('breadcrumb') || value.contains('bread crumb')) return '🍞';
    if (value.contains('crab') || value.contains('seafood')) return '🦀';
    if (value.contains('mixed vegetable')) return '🥗';
    if (value.contains('tomato')) return '🍅';
    if (value.contains('cucumber')) return '🥒';
    if (value.contains('onion')) return '🧅';
    if (value.contains('pepper') || value.contains('capsicum')) return '🫑';
    if (value.contains('feta') || value.contains('cheese')) return '🧀';
    if (value.contains('olive')) return '🫒';
    if (value.contains('oil')) return '🫗';
    if (value.contains('oregano') || value.contains('herb')) return '🌿';
    if (value.contains('chicken')) return '🍗';
    if (value.contains('beef') || value.contains('meat')) return '🥩';
    if (value.contains('fish') || value.contains('salmon')) return '🐟';
    if (value.contains('egg')) return '🥚';
    if (value.contains('rice')) return '🍚';
    if (value.contains('milk')) return '🥛';
    if (value.contains('mushroom')) return '🍄';
    if (value.contains('carrot')) return '🥕';
    if (value.contains('broccoli') || value.contains('spinach')) return '🥦';
    if (value.contains('potato')) return '🥔';
    if (value.contains('garlic')) return '🧄';
    if (value.contains('lemon')) return '🍋';
    if (value.contains('apple')) return '🍎';
    if (value.contains('banana')) return '🍌';
    // Never show a generic plate for an ingredient with an unavailable photo.
    // Use a neutral ingredient marker only as a last resort; known ingredient
    // families above always receive a meaningful food/herb/liquid visual.
    if (value.contains('sauce') || value.contains('oil') ||
        value.contains('wine') || value.contains('stock') ||
        value.contains('broth') || value.contains('milk')) return '🫗';
    if (value.contains('spice') || value.contains('seasoning') ||
        value.contains('powder') || value.contains('flakes')) return '🧂';
    if (value.contains('flour') || value.contains('starch')) return '🌾';
    if (value.contains('bean') || value.contains('pea') ||
        value.contains('lentil')) return '🫘';
    if (value.contains('noodle') || value.contains('pasta')) return '🍜';
    // For an unrecognised ingredient, show a neutral growing-food marker
    // rather than incorrectly labeling it as a plate or a specific vegetable.
    return '🌱';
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
        child: Text(
          _fallbackEmoji,
          style: TextStyle(fontSize: size * .48),
          textAlign: TextAlign.center,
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
