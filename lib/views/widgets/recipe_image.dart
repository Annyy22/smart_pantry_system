import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays a finished-dish photo from the recipe database.
///
/// Remote images are fetched through the project's allowlisted Supabase Edge
/// Function. This avoids depending on direct third-party image redirects in
/// Flutter's image decoder and gives one place to cache and diagnose failures.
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

  static const _supabaseHost = 'jgcfonrkmseuvoojbkvi.supabase.co';
  static const _proxyPath = '/functions/v1/recipe-image-proxy';

  String? get _sourceUrl {
    final value = imageUrl?.trim();
    if (value == null || value.isEmpty) {
      // A portion of the imported catalogue has no image_url. Try a
      // title-matched Wikimedia Commons photo with a public-domain/CC0
      // licence instead of leaving the recipe card blank.
      final cleanTitle = title.trim();
      if (cleanTitle.isEmpty) return null;
      return Uri.https(_supabaseHost, _proxyPath, {'title': cleanTitle}).toString();
    }

    final parsed = Uri.tryParse(value.startsWith('//') ? 'https:$value' : value);
    if (parsed == null || !parsed.hasAuthority) return null;
    if (parsed.scheme != 'https' && parsed.scheme != 'http') return null;
    if (parsed.host.isEmpty) return null;

    final source = parsed.scheme == 'http'
        ? parsed.replace(scheme: 'https').toString()
        : parsed.toString();

    // Uri.https safely percent-encodes the full source URL as a query value.
    return Uri.https(_supabaseHost, _proxyPath, {'url': source}).toString();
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

  @override
  Widget build(BuildContext context) {
    final url = _sourceUrl;
    Widget image = url == null
        ? _localFallback()
        : Image.network(
            url,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _localFallback(),
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Stack(
                fit: StackFit.expand,
                children: [
                  _localFallback(),
                  Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        value: progress.expectedTotalBytes == null
                            ? null
                            : progress.cumulativeBytesLoaded /
                                progress.expectedTotalBytes!,
                      ),
                    ),
                  ),
                ],
              );
            },
          );

    final radius = borderRadius;
    if (radius != null) {
      image = ClipRRect(borderRadius: radius, child: image);
    }

    return SizedBox(width: width, height: height, child: image);
  }
}
