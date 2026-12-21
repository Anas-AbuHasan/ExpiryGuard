/// Values stored in `users.role`.
class Roles {
  Roles._();
  static const supplier = 'supplier';
  static const store = 'store';
  static const household = 'household';
}

/// Business time zone used to decide what "today" means.
const businessTimeZone = 'Asia/Hebron';

/// Deterministic id for a supplier <-> store relationship.
String supplierStoreLinkId(String supplierId, String storeId) =>
    '${supplierId}_$storeId';
