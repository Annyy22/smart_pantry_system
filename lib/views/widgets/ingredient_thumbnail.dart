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
      'water': 'Water',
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
      // Common recipe-dataset wording and preparation variants.
      'fresh flat leaf parsley': 'Parsley',
      'dried parsley': 'Parsley',
      'fresh oregano': 'Oregano',
      'dried mixed herbs': 'Mixed Herbs',
      'mixed herbs': 'Mixed Herbs',
      'red pepper flakes': 'Chili Flakes',
      'crushed red pepper': 'Chili Flakes',
      'red pepper flakes crushed': 'Chili Flakes',
      'jalapeno pepper': 'Jalapeno',
      'jalapeño pepper': 'Jalapeno',
      'warm water': 'Water',
      'boiling water': 'Water',
      'filtered water': 'Water',
      'red wine vinegar': 'Red Wine Vinegar',
      'balsamic vinegar': 'Balsamic Vinegar',
      'apple cider vinegar': 'Apple Cider Vinegar',
      'white wine vinegar': 'White Wine Vinegar',
      'extra virgin olive oil': 'Olive Oil',
      'vegetable oil': 'Vegetable Oil',
      'sunflower oil': 'Sunflower Oil',
      'sesame oil': 'Sesame Oil',
      'cooking oil': 'Vegetable Oil',
      'soy sauce': 'Soy Sauce',
      'light soy sauce': 'Soy Sauce',
      'dark soy sauce': 'Soy Sauce',
      'fish sauce': 'Fish Sauce',
      'oyster sauce': 'Oyster Sauce',
      'tomato puree': 'Tomato Puree',
      'tomato paste': 'Tomato Paste',
      'vegetable stock': 'Vegetable Stock',
      'chicken stock': 'Chicken Stock',
      'vegetable broth': 'Vegetable Stock',
      'chicken broth': 'Chicken Stock',
      'spring onions': 'Spring Onions',
      'scallions': 'Spring Onions',
      'shallot': 'Shallots',
      'shallots': 'Shallots',
      'sweet potato': 'Sweet Potato',
      'sweet potatoes': 'Sweet Potato',
      'green peas': 'Peas',
      'peas': 'Peas',
      'sweetcorn': 'Sweetcorn',
      'corn': 'Sweetcorn',
      'bell peppers': 'Green Pepper',
      'red bell pepper': 'Red Pepper',
      'red pepper': 'Red Pepper',
      'yellow bell pepper': 'Yellow Pepper',
      'courgette': 'Courgette',
      'zucchini': 'Courgette',
      'aubergine': 'Aubergine',
      'eggplant': 'Aubergine',
      'chickpeas': 'Chickpeas',
      'kidney beans': 'Kidney Beans',
      'black beans': 'Black Beans',
      'lentils': 'Lentils',
      'prawns': 'Prawns',
      'shrimp': 'Prawns',
      'crab meat': 'Crabmeat',
      'minced beef': 'Beef',
      'ground beef': 'Beef',
      'bacon': 'Bacon',
      'ham': 'Ham',
      'sausage': 'Sausages',
      'sausages': 'Sausages',
      'plain flour': 'Flour',
      'all purpose flour': 'Flour',
      'cornflour': 'Corn Flour',
      'cornstarch': 'Corn Flour',
      'caster sugar': 'Sugar',
      'brown sugar': 'Brown Sugar',
      'icing sugar': 'Powdered Sugar',
      'baking powder': 'Baking Powder',
      'bicarbonate of soda': 'Baking Soda',
      'cream cheese': 'Cream Cheese',
      'double cream': 'Heavy Cream',
      'heavy cream': 'Heavy Cream',
      'coconut milk': 'Coconut Milk',
      'coconut cream': 'Coconut Cream',
      'parmesan': 'Parmesan',
      'parmesan cheese': 'Parmesan',
      'mozzarella': 'Mozzarella',
      'cheddar': 'Cheddar Cheese',
      'cheddar cheese': 'Cheddar Cheese',
      'white rice': 'Rice',
      'cooked rice': 'Rice',
      'basmati rice': 'Basmati Rice',
      'brown rice': 'Brown Rice',
      'egg noodles': 'Egg Noodles',
      'rice noodles': 'Rice Noodles',
      'spaghetti': 'Spaghetti',
      'penne': 'Penne',
    };

    // Exact aliases win first. For descriptive names such as "cream cheese"
    // or "red pepper flakes", test the longest phrase before broad matches.
    final exact = aliases[value];
    if (exact != null) return exact;
    final candidates = aliases.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));
    for (final entry in candidates) {
      if (value.contains(entry.key)) return entry.value;
    }

    if (value.isEmpty) return 'Mixed Spice';
    return value
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  String get _fallbackEmoji {
    final value = name
        .toLowerCase()
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (value.contains('frozen berries') || value.contains('berries')) return '🫐';
    if (value.contains('parsley') || value.contains('oregano') ||
        value.contains('herb') || value.contains('thyme') ||
        value.contains('rosemary') || value.contains('basil')) return '🌿';
    if (value.contains('chilli') || value.contains('chili') ||
        value.contains('pepper flakes') || value.contains('paprika')) return '🌶️';
    if (value.contains('vinegar') || value.contains('soy sauce') ||
        value.contains('fish sauce') || value.contains('oyster sauce') ||
        value.contains('stock') || value.contains('broth')) return '🍶';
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
    if (value.contains('pea')) return '🫛';
    if (value.contains('corn')) return '🌽';
    if (value.contains('zucchini') || value.contains('courgette')) return '🥒';
    if (value.contains('aubergine') || value.contains('eggplant')) return '🍆';
    if (value.contains('chickpea') || value.contains('kidney bean') ||
        value.contains('black bean') || value.contains('lentil')) return '🫘';
    if (value.contains('cucumber')) return '🥒';
    if (value.contains('onion')) return '🧅';
    if (value.contains('pepper') || value.contains('capsicum')) return '🫑';
    if (value.contains('feta') || value.contains('cheese')) return '🧀';
    if (value.contains('olive')) return '🫒';
    if (value.contains('oil')) return '🫗';
    if (value.contains('oregano') || value.contains('herb')) return '🌿';
    if (value.contains('chicken')) return '🍗';
    if (value.contains('prawn') || value.contains('shrimp')) return '🦐';
    if (value.contains('crab')) return '🦀';
    if (value.contains('ham') || value.contains('bacon') ||
        value.contains('sausage')) return '🥓';
    if (value.contains('beef') || value.contains('meat')) return '🥩';
    if (value.contains('fish') || value.contains('salmon')) return '🐟';
    if (value.contains('egg')) return '🥚';
    if (value.contains('rice')) return '🍚';
    if (value.contains('milk')) return '🥛';
    if (value.contains('mushroom')) return '🍄';
    if (value.contains('carrot')) return '🥕';
    if (value.contains('broccoli') || value.contains('spinach')) return '🥦';
    if (value.contains('potato')) return '🥔';
    if (value.contains('flour') || value.contains('starch')) return '🌾';
    if (value.contains('sugar') || value.contains('baking powder') ||
        value.contains('baking soda')) return '🧂';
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
    // The fallback is deliberately never a plate. Use a neutral ingredient
    // marker only when the ingredient has no supported photo or known family.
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
