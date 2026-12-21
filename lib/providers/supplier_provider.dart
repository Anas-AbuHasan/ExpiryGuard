import '../models/models.dart';
import '../repositories/product_repository.dart';
import '../repositories/store_repository.dart';
import '../services/expiry_service.dart';
import 'live_provider.dart';

/// Live data for the supplier: own batches + connected stores.
class SupplierProvider extends LiveProvider {
  SupplierProvider({
    required this.user,
    required this.products,
    required this.stores,
    required this.expiry,
  }) {
    start();
  }

  final AppUser user;
  final ProductRepository products;
  final StoreRepository stores;
  final ExpiryService expiry;

  List<ProductBatch> _batches = const [];
  List<SupplierStoreLink> _links = const [];
  bool _batchesLoaded = false;
  bool _linksLoaded = false;

  bool get loading => !(_batchesLoaded && _linksLoaded) && error == null;

  /// Nearest expiry first.
  List<ProductBatch> get batches => expiry.sortByExpiry(_batches);

  /// Active connected stores (used for the destination dropdown).
  List<SupplierStoreLink> get connectedStores =>
      _links.where((l) => l.isActive).toList();

  /// Most recently registered first.
  List<ProductBatch> recent([int n = 5]) {
    final list = _batches.toList()
      ..sort(
        (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
          a.createdAt ?? DateTime.now(),
        ),
      );
    return list.take(n).toList();
  }

  int get totalBatches => _batches.length;
  int get storeCount => connectedStores.length;

  @override
  void start() {
    listenTo(products.watchForSupplier(user.uid), (data) {
      _batches = data;
      _batchesLoaded = true;
    });
    listenTo(stores.watchLinksForSupplier(user.uid), (data) {
      _links = data;
      _linksLoaded = true;
    });
  }

  @override
  void resetState() {
    _batchesLoaded = false;
    _linksLoaded = false;
  }
}
