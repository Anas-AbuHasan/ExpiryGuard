DateTime? _ts(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// `users/{uid}` – profile of a supplier or store owner.
class AppUser {
  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    this.supplierName = '',
    required this.role,
    required this.isActive,
    this.createdAt,
  });

  final String uid;
  final String fullName;
  final String email;
  final String supplierName;
  final String role;
  final bool isActive;
  final DateTime? createdAt;

  AppUser copyWith({String? fullName, String? supplierName}) => AppUser(
    uid: uid,
    fullName: fullName ?? this.fullName,
    email: email,
    supplierName: supplierName ?? this.supplierName,
    role: role,
    isActive: isActive,
    createdAt: createdAt,
  );

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
    uid: m['id'] as String? ?? m['uid'] as String? ?? '',
    fullName: m['full_name'] as String? ?? m['fullName'] as String? ?? '',
    email: m['email'] as String? ?? '',
    supplierName:
        m['supplier_name'] as String? ?? m['supplierName'] as String? ?? '',
    role: m['role'] as String? ?? '',
    isActive: m['is_active'] as bool? ?? m['isActive'] as bool? ?? true,
    createdAt: _ts(m['created_at'] ?? m['createdAt']),
  );
}

/// `stores/{storeId}` – storeId is the owner's uid (one store per owner).
class StoreProfile {
  const StoreProfile({
    required this.storeId,
    required this.storeName,
    required this.ownerId,
    required this.invitationCode,
    required this.isActive,
    this.createdAt,
  });

  final String storeId;
  final String storeName;
  final String ownerId;
  final String invitationCode;
  final bool isActive;
  final DateTime? createdAt;

  factory StoreProfile.fromMap(Map<String, dynamic> m) => StoreProfile(
    storeId: m['store_id'] as String? ?? m['storeId'] as String? ?? '',
    storeName: m['store_name'] as String? ?? m['storeName'] as String? ?? '',
    ownerId: m['owner_id'] as String? ?? m['ownerId'] as String? ?? '',
    invitationCode:
        m['invitation_code'] as String? ?? m['invitationCode'] as String? ?? '',
    isActive: m['is_active'] as bool? ?? m['isActive'] as bool? ?? true,
    createdAt: _ts(m['created_at'] ?? m['createdAt']),
  );
}

/// `supplierStores/{supplierId_storeId}` – one supplier <-> store relation.
class SupplierStoreLink {
  const SupplierStoreLink({
    required this.supplierId,
    required this.supplierName,
    required this.supplierEmail,
    required this.storeId,
    required this.storeName,
    required this.status,
    this.linkedAt,
  });

  final String supplierId;
  final String supplierName;
  final String supplierEmail;
  final String storeId;
  final String storeName;
  final String status;
  final DateTime? linkedAt;

  bool get isActive => status == 'active';

  factory SupplierStoreLink.fromMap(Map<String, dynamic> m) =>
      SupplierStoreLink(
        supplierId: m['supplierId'] as String? ?? '',
        supplierName: m['supplierName'] as String? ?? '',
        supplierEmail: m['supplierEmail'] as String? ?? '',
        storeId: m['storeId'] as String? ?? '',
        storeName: m['storeName'] as String? ?? '',
        status: m['status'] as String? ?? 'active',
        linkedAt: _ts(m['linkedAt']),
      );
}

/// `productBatches/{batchId}` – ONE batch, from ONE supplier, for ONE store.
///
/// Dates are ISO date-only strings (`YYYY-MM-DD`). The expiry status is
/// never stored; it is derived by `ExpiryService`.
class ProductBatch {
  const ProductBatch({
    required this.batchId,
    required this.productName,
    required this.productionDate,
    required this.expiryDate,
    required this.quantity,
    required this.supplierId,
    required this.supplierName,
    required this.storeId,
    required this.storeName,
    this.batchNumber,
    this.barcode,
    this.imageUrl,
    this.imagePath,
    this.createdAt,
    this.updatedAt,
  });

  final String batchId;
  final String productName;
  final String productionDate;
  final String expiryDate;
  final int quantity;
  final String supplierId;
  final String supplierName;
  final String storeId;
  final String storeName;
  final int? batchNumber;
  final String? barcode;

  /// Storage object path. Older records may contain a download URL instead.
  final String? imagePath;
  final String? imageUrl;
  String? get imageLocation => imagePath ?? imageUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasImage => imageLocation?.isNotEmpty ?? false;

  factory ProductBatch.fromMap(Map<String, dynamic> m) => ProductBatch(
    batchId:
        m['batch_id'] as String? ??
        m['batchId'] as String? ??
        m['id'] as String? ??
        '',
    productName:
        m['product_name'] as String? ?? m['productName'] as String? ?? '',
    productionDate:
        m['production_date'] as String? ?? m['productionDate'] as String? ?? '',
    expiryDate: m['expiry_date'] as String? ?? m['expiryDate'] as String? ?? '',
    quantity: (m['quantity'] as num?)?.toInt() ?? 0,
    supplierId: m['supplier_id'] as String? ?? m['supplierId'] as String? ?? '',
    supplierName:
        m['supplier_name'] as String? ?? m['supplierName'] as String? ?? '',
    storeId: m['store_id'] as String? ?? m['storeId'] as String? ?? '',
    storeName: m['store_name'] as String? ?? m['storeName'] as String? ?? '',
    batchNumber: (m['batch_number'] as num?)?.toInt(),
    barcode: m['barcode'] as String?,
    imageUrl: m['image_url'] as String? ?? m['imageUrl'] as String?,
    imagePath: m['image_path'] as String? ?? m['imagePath'] as String?,
    createdAt: _ts(m['created_at'] ?? m['createdAt']),
    updatedAt: _ts(m['updated_at'] ?? m['updatedAt']),
  );
}

/// Values entered in the Add/Edit product form.
class ProductInput {
  const ProductInput({
    required this.productName,
    required this.productionDate,
    required this.expiryDate,
    required this.quantity,
    this.barcode,
  });

  final String productName;
  final String productionDate;
  final String expiryDate;
  final int quantity;
  final String? barcode;
}
