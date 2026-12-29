/// All user-facing text lives here (Arabic is the primary language).
///
/// To add English later, turn this class into an abstract `AppStrings`
/// with one implementation per language and expose it through a
/// `LocalizationsDelegate`. Screens only reference `S.xxx`, so no UI
/// code has to change besides replacing `S` with `S.of(context)`.
class S {
  static const household = 'بيتي';
  S._();

  // ---- General ----
  static const appName = 'ExpiryGuard';
  static const appTagline = 'مراقبة ذكية لصلاحية المنتجات';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const edit = 'تعديل';
  static const retry = 'إعادة المحاولة';
  static const copy = 'نسخ';
  static const close = 'إغلاق';
  static const confirm = 'تأكيد';
  static const all = 'الكل';
  static const loading = 'جارٍ التحميل...';
  static const unexpectedError = 'حدث خطأ غير متوقع، حاول مرة أخرى';
  static const requiredField = 'هذا الحقل مطلوب';
  static const noResults = 'لا توجد نتائج مطابقة';
  static const refresh = 'تحديث';

  // ---- Auth ----
  static const login = 'تسجيل الدخول';
  static const logout = 'تسجيل الخروج';
  static const register = 'إنشاء حساب';
  static const email = 'البريد الإلكتروني';
  static const password = 'كلمة المرور';
  static const confirmPassword = 'تأكيد كلمة المرور';
  static const fullName = 'الاسم الكامل';
  static const supplierBusinessName = 'اسم المورد';
  static const storeName = 'اسم المتجر';
  static const editProfile = 'تعديل معلومات الحساب';
  static const profileSaved = 'تم حفظ معلومات الحساب';
  static const accountType = 'نوع الحساب';
  static const supplier = 'مورّد';
  static const storeOwner = 'صاحب متجر';
  static const forgotPassword = 'نسيت كلمة المرور؟';
  static const noAccount = 'ليس لديك حساب؟';
  static const haveAccount = 'لديك حساب بالفعل؟';
  static const resetPasswordTitle = 'استعادة كلمة المرور';
  static const resetPasswordHint =
      'أدخل بريدك الإلكتروني وسنرسل لك رابط إعادة التعيين';
  static const sendLink = 'إرسال الرابط';
  static const resetLinkSent = 'تم إرسال رابط إعادة التعيين إلى بريدك';
  static const invalidEmail = 'البريد الإلكتروني غير صالح';
  static const passwordTooShort = 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
  static const passwordsDontMatch = 'كلمتا المرور غير متطابقتين';
  static const profileMissingTitle = 'تعذّر العثور على ملف حسابك';
  static const profileMissingBody =
      'تم تسجيل الدخول لكن بيانات الحساب غير مكتملة. يرجى تسجيل الخروج والمحاولة مجدداً.';
  static const accountDisabled = 'تم تعطيل هذا الحساب';

  // ---- Auth errors ----
  static const errUserNotFound = 'لا يوجد حساب بهذا البريد الإلكتروني';
  static const errWrongPassword = 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
  static const errEmailInUse = 'هذا البريد الإلكتروني مسجّل مسبقاً';
  static const errWeakPassword = 'كلمة المرور ضعيفة جداً';
  static const errNetwork = 'تعذّر الاتصال بالإنترنت';
  static const errTooMany = 'محاولات كثيرة، حاول لاحقاً';
  static const errPermission = 'ليست لديك صلاحية لتنفيذ هذه العملية';

  // ---- Navigation ----
  static const dashboard = 'الرئيسية';
  static const myProducts = 'منتجاتي';
  static const myStores = 'متاجري';
  static const profile = 'الحساب';
  static const allProducts = 'كل المنتجات';
  static const expiryAlerts = 'التنبيهات';
  static const suppliers = 'الموردون';

  // ---- Status ----
  static const statusValid = 'صالح';
  static const statusExpiringSoon = 'قارب على الانتهاء';
  static const statusUrgent = 'عاجل';
  static const statusExpired = 'منتهي';
  static const status = 'الحالة';

  // ---- Product fields ----
  static const productName = 'اسم المنتج';
  static const productionDate = 'تاريخ الإنتاج';
  static const expiryDate = 'تاريخ الانتهاء';
  static const quantity = 'الكمية';
  static const batchNumber = 'رقم الدفعة';
  static const barcode = 'الباركود';
  static const scanBarcode = 'مسح الباركود';
  static const cashier = 'الكاشير';
  static const deductStock = 'إضافة إلى القائمة';
  static const stockDeducted = 'تم خصم المنتجات من المخزون';
  static const cashierScannedItems = 'المنتجات الممسوحة';
  static const cashierCartEmpty = 'امسح باركود منتج لإضافته إلى القائمة';
  static const cashierConfirmDeduction = 'تأكيد خصم المخزون';
  static const cashierConfirmHint = 'سيتم خصم المنتجات والكميات التالية:';
  static const cashierDeductionComplete = 'تم خصم المنتجات من المخزون';
  static const cashierRemoveItem = 'إزالة المنتج من القائمة';
  static const cashierAddAtLeastOne = 'أضف منتجًا واحدًا قبل تأكيد الخصم';
  static const invalidCashierCart = 'تحقق من المنتجات والكميات في القائمة';
  static const barcodeNotFound = 'لا يوجد منتج بهذا الباركود في هذا المتجر';
  static const insufficientStock = 'الكمية المتوفرة غير كافية';
  static const householdConsumption = 'استهلاك من المنتج';
  static const consumptionQuantity = 'الكمية المستهلكة';
  static const itemFullyConsumed = 'انتهت الكمية وأُزيل المنتج من القائمة';
  static String quantityRemainingMessage(int quantity) =>
      'تم الخصم، المتبقي: $quantity';
  static const productQuantityAddedToBatch =
      'تمت إضافة الكمية إلى الدفعة الموجودة';
  static const batchMergeHint =
      'مع الباركود: تُدمج الكمية مع دفعة المورد والمتجر نفسيهما إذا تطابق الباركود وتاريخ الانتهاء، حتى لو اختلف تاريخ الإنتاج. دون باركود: يعتمد الدمج على اسم المنتج وتاريخي الإنتاج والانتهاء.';
  static const destinationStore = 'المتجر المستلم';
  static const supplierName = 'المورّد';
  static const remainingDays = 'الأيام المتبقية';
  static const registeredAt = 'تاريخ التسجيل';
  static const selectDate = 'اختر التاريخ';
  static const selectStore = 'اختر المتجر';
  static const store = 'المتجر';

  // ---- Product validation ----
  static const enterProductName = 'أدخل اسم المنتج';
  static const selectProductionDate = 'اختر تاريخ الإنتاج';
  static const selectExpiryDate = 'اختر تاريخ الانتهاء';
  static const productionAfterExpiry =
      'تاريخ الإنتاج لا يمكن أن يكون بعد تاريخ الانتهاء';
  static const quantityMustBePositive =
      'الكمية يجب أن تكون عدداً صحيحاً أكبر من صفر';
  static const selectDestinationStore = 'اختر المتجر المستلم';
  static const notConnectedToStore = 'أنت غير مرتبط بهذا المتجر';

  // ---- Product image ----
  static const productImage = 'صورة المنتج';
  static const addImage = 'إضافة صورة';
  static const changeImage = 'تغيير الصورة';
  static const removeImage = 'إزالة الصورة';
  static const uploadingImage = 'جارٍ رفع الصورة...';
  static const imageOptional = 'اختياري';

  // ---- Supplier ----
  static const supplierDashboard = 'لوحة المورّد';
  static const totalBatches = 'إجمالي الدفعات';
  static const connectedStores = 'المتاجر المرتبطة';
  static const quickAddProduct = 'إضافة منتج';
  static const recentBatches = 'آخر الدفعات المسجّلة';
  static const addProduct = 'إضافة دفعة منتج';
  static const editProduct = 'تعديل الدفعة';
  static const saveProduct = 'حفظ المنتج';
  static const productSaved = 'تم حفظ المنتج بنجاح';
  static const productSavedWithoutImage =
      'تم حفظ المنتج. تعذّر إرفاق الصورة، ويمكنك إضافتها من تعديل المنتج.';
  static const oldImageCleanupFailed =
      'تم حفظ التعديلات، وتعذّر حذف ملف الصورة السابق.';
  static const productUpdated = 'تم تحديث الدفعة بنجاح';
  static const productDeleted = 'تم حذف الدفعة';
  static const deleteProductTitle = 'حذف الدفعة';
  static const deleteProductBody = 'هل تريد حذف هذه الدفعة نهائياً؟';
  static const searchProduct = 'ابحث باسم المنتج';
  static const noProductsSupplier = 'لم تسجّل أي دفعات بعد';
  static const noProductsSupplierHint =
      'ابدأ بإضافة أول دفعة منتج لمتجر مرتبط بك';
  static const connectStoreFirst = 'اربط متجراً أولاً';
  static const connectStoreFirstHint =
      'لإضافة منتجات، اربط حسابك بمتجر باستخدام كود الدعوة';

  // ---- My Stores ----
  static const connectStore = 'ربط متجر';
  static const invitationCode = 'كود الدعوة';
  static const enterInvitationCode = 'أدخل كود دعوة المتجر';
  static const invitationCodeHint = 'اطلب الكود من صاحب المتجر';
  static const connect = 'ربط';
  static const connected = 'مرتبط';
  static const linkedOn = 'تاريخ الربط';
  static const noStoresYet = 'لا توجد متاجر مرتبطة';
  static const storeConnected = 'تم ربط المتجر بنجاح';
  static const invalidCode = 'كود الدعوة غير صحيح أو لم يعد صالحاً';
  static const alreadyConnected = 'أنت مرتبط بهذا المتجر بالفعل';

  // ---- Store owner ----
  static const storeDashboard = 'لوحة المتجر';
  static const totalProductBatches = 'إجمالي دفعات المنتجات';
  static const expiringSoonBatches = 'قاربت على الانتهاء';
  static const expiredBatches = 'دفعات منتهية';
  static const urgentProducts = 'منتجات تحتاج انتباهك';
  static const latestBatches = 'أحدث الدفعات المسجّلة';
  static const viewAll = 'عرض الكل';
  static const allClear = 'لا توجد منتجات تحتاج انتباهاً حالياً';
  static const noProductsStore = 'لا توجد منتجات بعد';
  static const noProductsStoreHint =
      'شارك كود الدعوة مع مورّديك ليبدؤوا بتسجيل منتجاتهم هنا';
  static const filterBySupplier = 'المورّد';
  static const filterByStatus = 'الحالة';
  static const filterByStore = 'المتجر';
  static const sortNearestExpiry = 'مرتّبة حسب أقرب انتهاء';
  static const noAlerts = 'لا توجد تنبيهات';
  static const noAlertsHint = 'جميع المنتجات صالحة حالياً';
  static const productDetails = 'تفاصيل المنتج';
  static const connectedSuppliers = 'الموردون المرتبطون';
  static const noSuppliersYet = 'لا يوجد موردون مرتبطون بعد';
  static const noSuppliersHint = 'شارك كود الدعوة مع المورّدين لربطهم بمتجرك';
  static const shareCodeTitle = 'كود دعوة متجرك';
  static const shareCodeHint = 'شارك هذا الكود مع مورّديك لربطهم بمتجرك';
  static const codeCopied = 'تم نسخ الكود';
  static const regenerateCode = 'إنشاء كود جديد';
  static const regenerateTitle = 'إنشاء كود جديد؟';
  static const regenerateBody =
      'سيتوقف الكود الحالي عن العمل لمن لم يربط بعد. الموردون المرتبطون حالياً لن يتأثروا.';
  static const codeRegenerated = 'تم إنشاء كود جديد';
  static const readOnlyNote = 'هذه البيانات أدخلها المورّد ولا يمكن تعديلها';

  // ---- Profile / notifications ----
  static const role = 'الدور';
  static const pushNotifications = 'إشعارات الجهاز';
  static const viewProductNotification = 'عرض المنتج';
  static String newProductNotification(String product, String supplier) =>
      'أرسل $supplier منتجًا جديدًا: $product';
  static const pushEnable = 'تفعيل إشعارات الجهاز';
  static const pushEnabled = 'تم تسجيل هذا الجهاز لاستقبال الإشعارات';
  static const pushDenied = 'لم يتم منح إذن الإشعارات';
  static const pushUnsupportedWeb = 'إشعارات الجهاز غير مفعّلة على نسخة الويب';
  static const pushFailed = 'تعذّر تفعيل الإشعارات على هذا الجهاز';
  static const pushNote = 'التنبيهات متاحة داخل التطبيق.';

  // ---- Parameterised text ----
  static const _months = [
    'كانون الثاني',
    'شباط',
    'آذار',
    'نيسان',
    'أيار',
    'حزيران',
    'تموز',
    'آب',
    'أيلول',
    'تشرين الأول',
    'تشرين الثاني',
    'كانون الأول',
  ];

  /// Gregorian date, e.g. `20 تشرين الثاني 2026`, from an ISO `YYYY-MM-DD`.
  static String formatIsoDate(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) return iso;
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (m == null || d == null || m < 1 || m > 12) return iso;
    return '$d ${_months[m - 1]} ${parts[0]}';
  }

  static String formatDateTime(DateTime? dt) {
    if (dt == null) return '-';
    final l = dt.toLocal();
    final h = l.hour.toString().padLeft(2, '0');
    final mi = l.minute.toString().padLeft(2, '0');
    return '${l.day} ${_months[l.month - 1]} ${l.year} - $h:$mi';
  }

  /// Arabic number agreement for "days".
  static String daysCount(int n) {
    final a = n.abs();
    if (a == 1) return 'يوم واحد';
    if (a == 2) return 'يومان';
    if (a >= 3 && a <= 10) return '$a أيام';
    return '$a يوماً';
  }

  /// Short remaining-days label for cards.
  static String remainingLabel(int days) {
    if (days > 1) return 'متبقي ${daysCount(days)}';
    if (days == 1) return 'متبقي يوم واحد';
    if (days == 0) return 'انتهى اليوم (0 أيام متبقية)';
    return 'انتهى منذ ${daysCount(-days)}';
  }

  /// Sentence used on the alerts page.
  static String alertMessage(String product, int days) {
    if (days > 1) return 'ستنتهي صلاحية $product بعد ${daysCount(days)}';
    if (days == 1) return 'ستنتهي صلاحية $product بعد يوم واحد';
    if (days == 0) return 'انتهت صلاحية $product اليوم (0 أيام متبقية)';
    return 'انتهت صلاحية $product منذ ${daysCount(-days)}';
  }

  static String quantityUnits(int q) => '$q وحدة';
  static String connectedAs(String name) => 'مرحباً، $name';
  static String confirmDeleteNamed(String name) =>
      'هل تريد حذف دفعة "$name" نهائياً؟';
}
