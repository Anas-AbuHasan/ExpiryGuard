import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat, instantiateImageCodec;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/app_exception.dart';

/// Reads and writes batch-owned Storage objects.
///
/// Images are stored at `product_images/{batchId}/{fileName}`.
/// A maximum dimension of 800px is requested from the picker to keep
/// uploads fast and storage costs low.
class ImageUploadService {
  ImageUploadService({FirebaseStorage? storage, this.emulatorHost})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;
  final String? emulatorHost;
  final _picker = ImagePicker();

  static const double _maxDimension = 800;
  static const int _maxBytes = 5 * 1024 * 1024;

  /// Opens the gallery (or file picker on web). Returns null on cancellation.
  Future<PickedImage?> pickImage() async {
    final xFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: _maxDimension,
      maxHeight: _maxDimension,
      imageQuality: 80,
    );
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    if (bytes.isEmpty || bytes.length >= _maxBytes) {
      throw AppException('اختَر صورة بحجم أقل من 5 ميغابايت.');
    }
    final extension = xFile.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' || 'gif' || 'webp' || 'bmp' => 'image/$extension',
      _ => null,
    };
    try {
      final codec = await instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        try {
          if (contentType != null) {
            return PickedImage(bytes: bytes, contentType: contentType);
          }
          final png = await frame.image.toByteData(format: ImageByteFormat.png);
          if (png == null) throw AppException('تعذّر تجهيز الصورة للرفع.');
          if (png.lengthInBytes >= _maxBytes) {
            throw AppException('اختَر صورة بحجم أقل من 5 ميغابايت.');
          }
          return PickedImage(
            bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
            contentType: 'image/png',
          );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException('صيغة الصورة غير مدعومة على هذا الجهاز.');
    }
  }

  /// Uploads [image] and returns its Storage object path.
  Future<String> upload({
    required String batchId,
    required PickedImage image,
  }) async {
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final meta = SettableMetadata(contentType: image.contentType);
    try {
      final ref = _storage.ref('product_images/$batchId/$id');
      await ref.putData(image.bytes, meta);
      return ref.fullPath;
    } on FirebaseException catch (error) {
      debugPrint(
        'Product image upload failed (${error.code}): ${error.message}',
      );
      final message = switch (error.code) {
        'unauthenticated' => 'سجّل الدخول مجدداً ثم أعد رفع الصورة.',
        'unauthorized' =>
          'رفض Firebase Storage الوصول. تحقق من قواعد التخزين وحالة الفوترة.',
        'bucket-not-found' || 'no-default-bucket' || 'project-not-found' =>
          'تعذّر العثور على مساحة التخزين. تحقق من إعداد Firebase Storage.',
        'quota-exceeded' => 'تحقق من خطة Blaze وحصة التخزين في Firebase.',
        'retry-limit-exceeded' =>
          'انتهت مهلة رفع الصورة. تحقق من الاتصال وحاول مجدداً.',
        _ => 'تعذّر رفع الصورة (${error.code}). حاول مجدداً.',
      };
      throw AppException(message);
    }
  }

  Reference? _imageRef(String? location, String batchId) {
    if (location == null || location.isEmpty) return null;
    try {
      final ref = location.startsWith('product_images/')
          ? _storage.ref(location)
          : _storage.refFromURL(location);
      return ref.bucket == _storage.ref().bucket &&
              ref.parent?.fullPath == 'product_images/$batchId'
          ? ref
          : null;
    } on ArgumentError {
      return null;
    } on FirebaseException {
      return null;
    }
  }

  Future<Uint8List?> readImage(
    String location, {
    required String batchId,
  }) async {
    final ref = _imageRef(location, batchId);
    if (ref == null) return null;
    if (!kIsWeb) return ref.getData(_maxBytes);

    // FlutterFire's web getData implementation uses a bearer download URL.
    // Request the media endpoint using the signed-in user's ID token instead.
    final token = await FirebaseAuth.instanceFor(
      app: _storage.app,
    ).currentUser?.getIdToken();
    if (token == null) return null;
    final host = emulatorHost;
    final uri = Uri(
      scheme: host == null ? 'https' : 'http',
      host: host ?? 'firebasestorage.googleapis.com',
      port: host == null ? null : 9199,
      pathSegments: ['v0', 'b', ref.bucket, 'o', ref.fullPath],
      queryParameters: {'alt': 'media'},
    );
    final response = await http.get(
      uri,
      headers: {'Authorization': 'Firebase $token'},
    );
    if (response.statusCode != 200 || response.bodyBytes.length >= _maxBytes) {
      return null;
    }
    return response.bodyBytes;
  }

  Future<void> deleteImage(String? location, {required String batchId}) async {
    final ref = _imageRef(location, batchId);
    if (ref != null) await _delete(ref);
  }

  /// Includes abandoned replacements, while the batch still authorizes access.
  Future<void> deleteBatchImages(String batchId) async {
    final result = await _storage.ref('product_images/$batchId').listAll();
    for (final ref in result.items) {
      await _delete(ref);
    }
  }

  Future<void> _delete(Reference ref) async {
    try {
      await ref.delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }
}

/// A picked image ready for upload.
class PickedImage {
  const PickedImage({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}
