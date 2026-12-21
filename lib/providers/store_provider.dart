import '../models/models.dart';
import '../repositories/product_repository.dart';
import '../repositories/store_repository.dart';
import '../services/expiry_service.dart';
import 'live_provider.dart';

/// Live data for a store owner: the store profile, ALL its batches (from
/// every supplier) and its connected suppliers.
class StoreProvider extends LiveProvider {
  StoreProvider({
    required this.storeId,
    required this.products,
    required this.stores,
    required this.expiry,
    this.onNewBatch,
  }) {
    start();
  }

  final String storeId;
  final ProductRepository products;
  final StoreRepository stores;
  final ExpiryService expiry;
  final void Function(ProductBatch)? onNewBatch;
  final Set<String> _seenBatchIds = {};
  bool _hasServerBaseline = false;

  StoreProfile? _store;
  List<ProductBatch> _batches = const [];
  List<SupplierStoreLink> _links = const [];
  bool _storeLoaded = false;
  bool _batchesLoaded = false;
  bool _linksLoaded = false;

  bool get loading =>
      !(_storeLoaded && _batchesLoaded && _linksLoaded) && error == null;

  StoreProfile? get store => _store;

  /// Every batch assigned to this store, nearest expiry first.
  List<ProductBatch> get batches => expiry.sortByExpiry(_batches);

  List<SupplierStoreLink> get suppliers => _links;

  ExpiryCounts get counts => expiry.counts(_batches);

  /// Batches that are not valid, most urgent first.
  List<ProductBatch> get alerts => expiry.alerts(_batches);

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

  /// Looks a batch up by id so detail pages stay live.
  ProductBatch? batchById(String id) {
    for (final b in _batches) {
      if (b.batchId == id) return b;
    }
    return null;
  }

  Future<void> regenerateInviteCode() {
    final s = _store;
    if (s == null) return Future.value();
    return stores.regenerateInviteCode(s);
  }

  void refreshFromServer() => refresh();

  void removeBatch(String batchId) {
    _batches = _batches.where((item) => item.batchId != batchId).toList();
    notifyListeners();
  }

  @override
  void start() {
    listenTo(stores.watchStore(storeId), (data) {
      _store = data;
      _storeLoaded = true;
    });
    listenTo(
      products.watchForStore(
        storeId,
        onServerBatches: (batches) {
          for (final batch in batches) {
            final firstSeen = _seenBatchIds.add(batch.batchId);
            if (_hasServerBaseline &&
                firstSeen &&
                batch.createdAt != null &&
                batch.createdAt == batch.updatedAt) {
              onNewBatch?.call(batch);
            }
          }
          _hasServerBaseline = true;
        },
      ),
      (data) {
        _batches = data;
        _batchesLoaded = true;
      },
    );
    listenTo(stores.watchLinksForStore(storeId), (data) {
      _links = data;
      _linksLoaded = true;
    });
  }

  @override
  void resetState() {
    _storeLoaded = false;
    _batchesLoaded = false;
    _linksLoaded = false;
  }
}
