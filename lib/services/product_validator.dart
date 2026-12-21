import '../l10n/strings.dart';
import 'expiry_service.dart';

/// Pure validation used by the product form (rules are mirrored in
/// `firestore.rules`, which is the real enforcement point).
class ProductValidator {
  ProductValidator._();

  static String? name(String? v) =>
      (v == null || v.trim().isEmpty) ? S.enterProductName : null;

  static String? quantity(String? v) {
    final n = int.tryParse((v ?? '').trim());
    return (n == null || n <= 0) ? S.quantityMustBePositive : null;
  }

  /// Both dates are ISO strings; null/empty means "not selected".
  static String? dates(String? production, String? expiry) {
    final p = IsoDate.parse(production);
    final e = IsoDate.parse(expiry);
    if (p == null) return S.selectProductionDate;
    if (e == null) return S.selectExpiryDate;
    if (p.isAfter(e)) return S.productionAfterExpiry;
    return null;
  }
}
