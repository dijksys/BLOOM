import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';

/// Portada de una canción con caché nativa en disco y sustitución neutral.
class Artwork extends ConsumerStatefulWidget {
  const Artwork({
    super.key,
    required this.contentUri,
    required this.cacheKey,
    required this.size,
    this.borderRadius = 12,
  });

  final String contentUri;
  final String cacheKey;
  final double size;
  final double borderRadius;

  @override
  ConsumerState<Artwork> createState() => _ArtworkState();
}

class _ArtworkState extends ConsumerState<Artwork> {
  Future<String?>? _artworkFuture;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant Artwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentUri != widget.contentUri ||
        oldWidget.cacheKey != widget.cacheKey) {
      _resolve();
    }
  }

  void _resolve() {
    _artworkFuture = ref
        .read(artworkProvider)
        .artworkPath(contentUri: widget.contentUri, cacheKey: widget.cacheKey);
  }

  @override
  Widget build(BuildContext context) {
    final pixelSize = widget.size.isFinite
        ? (widget.size * MediaQuery.devicePixelRatioOf(context)).round()
        : null;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: FutureBuilder<String?>(
          future: _artworkFuture,
          builder: (context, snapshot) {
            final path = snapshot.data;
            if (path == null) return _placeholder();
            return Image.file(
              File(path),
              fit: BoxFit.cover,
              cacheWidth: pixelSize != null && pixelSize > 0 ? pixelSize : null,
              errorBuilder: (_, _, _) => _placeholder(),
            );
          },
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Image.asset(
      'assets/images/cover_placeholder.png',
      fit: BoxFit.cover,
      cacheWidth: widget.size.isFinite && widget.size > 0
          ? (widget.size * MediaQuery.devicePixelRatioOf(context)).round()
          : null,
      errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFF5F5F5)),
    );
  }
}
