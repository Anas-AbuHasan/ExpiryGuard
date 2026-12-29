import 'package:expiry_guard/models/cashier_cart_line.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('scans of the same product accumulate in one quantity', () {
    final line = CashierCartLine('Milk')
      ..addScan('ean-a')
      ..addScan('ean-a')
      ..addScan('ean-b');

    expect(line.quantity, 3);
    expect(line.barcodeQuantities, {'ean-a': 2, 'ean-b': 1});
  });

  test('manual quantity changes preserve barcode allocations', () {
    final line = CashierCartLine('Milk')
      ..addScan('ean-a')
      ..addScan('ean-b')
      ..setQuantity(4);

    expect(line.barcodeQuantities, {'ean-a': 1, 'ean-b': 3});

    line.setQuantity(2);
    expect(line.barcodeQuantities, {'ean-a': 1, 'ean-b': 1});
    expect(line.toConsumptionItems(), [
      {'barcode': 'ean-a', 'quantity': 1},
      {'barcode': 'ean-b', 'quantity': 1},
    ]);
  });

  test('product names group regardless of case or outer whitespace', () {
    expect(cashierProductKey('  Milk '), cashierProductKey('milk'));
  });

  test('products selected without barcode use batch allocations', () {
    final line = CashierCartLine('Milk')..addBatch('batch-a');

    line.setQuantity(3);
    expect(line.quantity, 3);
    expect(line.batchQuantities, {'batch-a': 3});
    expect(line.toConsumptionItems(), [
      {'batch_id': 'batch-a', 'quantity': 3},
    ]);
  });
}
