import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays the recipe's finished-dish photo when one is available.
///
/// If the recipe photo is missing or fails to load, a neutral local placeholder
/// is shown instead of an ingredient photo that could misrepresent the dish.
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
    ];

    Widget image = _networkChain(urls, 0);
    final radius = borderRadius;
    if (radius != null) {
      image = ClipRRect(borderRadius: radius, child: image);
    }

    return SizedBox(width: width, height: height, child: image);
  }
}
