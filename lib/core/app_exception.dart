import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/strings.dart';

/// An error whose message is safe and meaningful to show to the user.
class AppException implements Exception {
  AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Converts any thrown object into a short Arabic message for the UI.
String errorText(Object error) {
  if (error is AppException) return error.message;
  if (error is StorageException) {
    if (error.statusCode == '413') {
      return 'حجم الصورة كبير جدًا. اختر صورة أقل من 5 ميغابايت.';
    }
    if (error.statusCode == '403') {
      return 'لا توجد صلاحية رفع الصورة. تحقق من تسجيل الدخول وسياسة Storage.';
    }
    if (error.statusCode == '404') {
      return 'مساحة الصور غير متوفرة. تحقق من bucket الخاص بالصور.';
    }
    if (error.message.isNotEmpty) {
      return 'تعذر رفع الصورة: ${error.message}';
    }
  }
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return S.errWrongPassword;
      case 'email_exists':
      case 'user_already_exists':
        return S.errEmailInUse;
      case 'weak_password':
        return S.errWeakPassword;
      case 'email_not_confirmed':
        return 'يجب تأكيد البريد الإلكتروني قبل تسجيل الدخول.';
      case 'invalid_email':
        return S.invalidEmail;
      case 'signup_disabled':
        return 'إنشاء حسابات جديدة غير متاح حاليًا.';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return S.errTooMany;
      case 'network_error':
        return S.errNetwork;
    }
    if (error.statusCode == '429') return S.errTooMany;
    if (error.statusCode == '422') return S.invalidEmail;
    if (error.message.contains('Database error saving new user')) {
      return 'تعذّر حفظ بيانات الحساب في قاعدة البيانات. يرجى المحاولة مجددًا.';
    }
    if (error.message.contains('Invalid account role') ||
        error.message.contains('Store name is required')) {
      return 'بيانات نوع الحساب غير مكتملة. راجع البيانات وحاول مجددًا.';
    }
    return S.unexpectedError;
  }
  if (error is PostgrestException) {
    if (error.code == '42501') {
      return 'ليست لديك صلاحية عرض هذه البيانات. تحقق من إعدادات الحساب والصلاحيات.';
    }
    if (error.code == 'PGRST116') {
      return 'تعذّر العثور على البيانات المطلوبة.';
    }
    if (error.code == 'PGRST301') return S.errNetwork;
    if (error.message.isNotEmpty) {
      return 'حدث خطأ في تحميل البيانات: ${error.message}';
    }
  }
  return S.unexpectedError;
}
