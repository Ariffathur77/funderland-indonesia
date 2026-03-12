import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class EventBannerImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const EventBannerImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final r = borderRadius ?? BorderRadius.circular(12);

    // NOTE:
    // Flutter Web sering bikin blob cache (blob:http://...) dan "nahan" gambar lama.
    // Solusi paling stabil: di WEB jangan CachedNetworkImage -> pakai Image.network + UniqueKey().
    if (kIsWeb) {
      return ClipRRect(
        borderRadius: r,
        child: Image.network(
          url,
          key: UniqueKey(), // 🔥 PAKSA reload (hindari blob lama)
          width: width,
          height: height,
          fit: fit,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) => _errorBox(),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return _loadingBox();
          },
        ),
      );
    }

    // Mobile/Desktop non-web: boleh CachedNetworkImage
    return ClipRRect(
      borderRadius: r,
      child: CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, _) => _loadingBox(),
        errorWidget: (context, _, __) => _errorBox(),
      ),
    );
  }

  Widget _loadingBox() {
    return Container(
      width: width,
      height: height,
      color: Colors.black12,
      alignment: Alignment.center,
      child: const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }

  Widget _errorBox() {
    return Container(
      width: width,
      height: height,
      color: Colors.black12,
      alignment: Alignment.center,
      child: const Icon(Icons.broken_image_outlined),
    );
  }
}
