import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../core/cdn/cdn_resolver.dart';

class StudiconAvatar extends StatelessWidget {
  final int studiconId;
  final StudiconPose pose;
  final double size;
  final bool isStudying;
  final String? customAvatarUrl;

  const StudiconAvatar({
    super.key,
    required this.studiconId,
    this.pose = StudiconPose.normal1,
    this.size = 120,
    this.isStudying = true,
    this.customAvatarUrl,
  });

  Widget _buildFallbackAsset(String fallbackAsset, int cachePx) {
    return Image.asset(
      fallbackAsset,
      width: size,
      height: size,
      cacheWidth: cachePx,
      cacheHeight: cachePx,
      fit: BoxFit.contain,
    );
  }

  Widget _buildStudiconOrDefault(int cachePx, String fallbackAsset) {
    if (studiconId <= 0 || studiconId == -1) {
      return _buildFallbackAsset(fallbackAsset, cachePx);
    }

    final primaryUrl = CdnResolver.studiconUrl(studiconId, pose);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: CachedNetworkImage(
        key: ValueKey(primaryUrl),
        imageUrl: primaryUrl,
        memCacheWidth: cachePx,
        memCacheHeight: cachePx,
        width: size,
        height: size,
        fit: BoxFit.contain,
        placeholder: (context, url) => SizedBox(
          width: size,
          height: size,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (context, url, error) =>
            _buildFallbackAsset(fallbackAsset, cachePx),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Decode at the size it is drawn (capped at 192px): group grids show
    // dozens of avatars and full-size bitmaps add up quickly.
    final cachePx =
        (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, 192);
    final fallbackAsset = CdnResolver.defaultStudiconAsset(
      pose,
      isStudying: isStudying,
    );

    final customUrl = customAvatarUrl?.trim();
    if (customUrl != null && customUrl.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          key: ValueKey(customUrl),
          imageUrl: customUrl,
          memCacheWidth: cachePx,
          memCacheHeight: cachePx,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (context, url) => SizedBox(
            width: size,
            height: size,
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          errorWidget: (context, url, error) =>
              _buildStudiconOrDefault(cachePx, fallbackAsset),
        ),
      );
    }

    return _buildStudiconOrDefault(cachePx, fallbackAsset);
  }
}

/// Shows [child] in greyscale and dimmed when [enabled]: members who are not
/// studying keep their own avatar, just without colour.
class Greyed extends StatelessWidget {
  const Greyed({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  static const ColorFilter _greyscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.55, 0,
  ]);

  @override
  Widget build(BuildContext context) =>
      enabled ? ColorFiltered(colorFilter: _greyscale, child: child) : child;
}
