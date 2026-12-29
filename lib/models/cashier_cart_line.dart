class CashierCartLine {
  CashierCartLine(this.productName);

  final String productName;
  final Map<String, int> _barcodeQuantities = {};
  final Map<String, int> _batchQuantities = {};

  Map<String, int> get barcodeQuantities =>
      Map.unmodifiable(_barcodeQuantities);
  Map<String, int> get batchQuantities => Map.unmodifiable(_batchQuantities);

  int get quantity =>
      _barcodeQuantities.values.fold(0, (total, count) => total + count) +
      _batchQuantities.values.fold(0, (total, count) => total + count);

  void addScan(String barcode) {
    _barcodeQuantities.update(barcode, (count) => count + 1, ifAbsent: () => 1);
  }

  void addBatch(String batchId) {
    _batchQuantities.update(batchId, (count) => count + 1, ifAbsent: () => 1);
  }

  void setQuantity(int value) {
    if (value < 1 || (_barcodeQuantities.isEmpty && _batchQuantities.isEmpty)) {
      throw ArgumentError.value(value, 'value', 'Must be a positive quantity.');
    }

    var difference = value - quantity;
    if (difference > 0) {
      if (_barcodeQuantities.isNotEmpty) {
        final latestBarcode = _barcodeQuantities.keys.last;
        _barcodeQuantities.update(latestBarcode, (count) => count + difference);
      } else {
        final latestBatch = _batchQuantities.keys.last;
        _batchQuantities.update(latestBatch, (count) => count + difference);
      }
      return;
    }

    var remainingToRemove = -difference;
    for (final map in [_batchQuantities, _barcodeQuantities]) {
      for (final key in map.keys.toList().reversed) {
        final count = map[key]!;
        final removed = count < remainingToRemove ? count : remainingToRemove;
        if (removed == count) {
          map.remove(key);
        } else {
          map[key] = count - removed;
        }
        remainingToRemove -= removed;
        if (remainingToRemove == 0) break;
      }
      if (remainingToRemove == 0) break;
    }
  }

  List<Map<String, Object>> toConsumptionItems() => [
    for (final entry in _barcodeQuantities.entries)
      {'barcode': entry.key, 'quantity': entry.value},
    for (final entry in _batchQuantities.entries)
      {'batch_id': entry.key, 'quantity': entry.value},
  ];
}

String cashierProductKey(String productName) =>
    productName.trim().toLowerCase();
