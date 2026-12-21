import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/image_upload_service.dart';

class ProductImage extends StatefulWidget {
  const ProductImage({
    super.key,
    required this.batchId,
    required this.location,
    required this.fallback,
    required this.fit,
    this.width,
    this.height,
  });

  final String batchId;
  final String location;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  late Future<Uint8List?> _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.batchId != oldWidget.batchId ||
        widget.location != oldWidget.location) {
      _load();
    }
  }

  void _load() {
    _bytes = context.read<ImageUploadService>().readImage(
      widget.location,
      batchId: widget.batchId,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done || bytes == null) {
        return widget.fallback;
      }
      return Image.memory(
        bytes,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}
