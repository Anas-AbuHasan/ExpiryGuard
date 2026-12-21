import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_exception.dart';

class PickedImage {
  const PickedImage({required this.bytes, required this.contentType});
  final Uint8List bytes;
  final String contentType;
}

class ImageUploadService {
  ImageUploadService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  final _picker = ImagePicker();
  static const int _maxBytes = 5 * 1024 * 1024;

  Future<PickedImage?> pickImage() async {
    final xFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 95,
    );
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    if (bytes.isEmpty || bytes.length >= _maxBytes) {
      throw AppException('اختَر صورة بحجم أقل من 5 ميغابايت.');
    }
    final extension = xFile.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'bmp' => 'image/bmp',
      _ => 'image/jpeg',
    };
    return PickedImage(bytes: bytes, contentType: contentType);
  }

  Future<String> upload({
    required String batchId,
    required PickedImage image,
  }) async {
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final path = 'product_images/$batchId/$id';
    try {
      await _client.storage.from('product-images').uploadBinary(
        path,
        image.bytes,
        fileOptions: FileOptions(
          contentType: image.contentType,
          upsert: false,
          cacheControl: '3600',
        ),
      );
    } on StorageException catch (error) {
      throw AppException(
        error.statusCode == '403'
            ? 'لا توجد صلاحية رفع الصورة. تحقق من تسجيل الدخول.'
            : 'تعذر رفع الصورة: ${error.message}',
      );
    }
    return path;
  }

  Future<Uint8List?> readImage(
    String location, {
    required String batchId,
  }) async {
    if (location.isEmpty) return null;
    final path = location.startsWith('product_images/')
        ? location
        : 'product_images/$batchId/$location';
    try {
      return await _client.storage
          .from('product-images')
          .download(path);
    } on StorageException {
      return null;
    }
  }

  Future<void> deleteImage(String? location, {required String batchId}) async {
    if (location == null || location.isEmpty) return;
    await _client.storage.from('product-images').remove([location]);
  }

  Future<void> deleteBatchImages(String batchId) async {
    final files = await _client.storage
        .from('product-images')
        .list(path: 'product_images/$batchId');
    if (files.isEmpty) return;
    await _client.storage.from('product-images').remove(
      files.map((file) => 'product_images/$batchId/${file.name}').toList(),
    );
  }
}
