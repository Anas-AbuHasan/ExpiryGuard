import 'package:expiry_guard/models/models.dart';
import 'package:expiry_guard/repositories/auth_repository.dart';
import 'package:expiry_guard/services/expiry_service.dart';
import 'package:expiry_guard/services/product_validator.dart';
import 'package:flutter_test/flutter_test.dart';

ProductBatch batch(
  String name,
  String expiry, {
  String supplier = 'A',
  String production = '2026-01-01',
  int qty = 1,
}) => ProductBatch(
  batchId: '$name-$expiry-$supplier',
  productName: name,
  productionDate: production,
  expiryDate: expiry,
  quantity: qty,
  supplierId: supplier,
  supplierName: 'Supplier $supplier',
  storeId: 's1',
  storeName: 'ABC Market',
);

void main() {
  // "Today" is fixed: 2026-11-10.
  final service = ExpiryService(
    todayProvider: () => DateTime.utc(2026, 11, 10),
  );

  group('remaining days & status (Scenario 4)', () {
    final cases = <String, (int, ExpiryStatus)>{
      '2026-11-25': (15, ExpiryStatus.valid), // 15 days
      '2026-11-18': (8, ExpiryStatus.valid), // 8 days -> still valid
      '2026-11-17': (7, ExpiryStatus.expiringSoon), // 7 days
      '2026-11-14': (4, ExpiryStatus.expiringSoon), // 4 days
      '2026-11-13': (3, ExpiryStatus.urgent), // 3 days
      '2026-11-11': (1, ExpiryStatus.urgent), // tomorrow
      '2026-11-10': (0, ExpiryStatus.expired), // today
      '2026-11-09': (-1, ExpiryStatus.expired), // yesterday
      '2026-01-01': (-313, ExpiryStatus.expired), // long past
    };
    cases.forEach((date, expected) {
      test('$date -> ${expected.$1} days, ${expected.$2.name}', () {
        expect(service.remainingDays(date), expected.$1);
        expect(service.statusOf(batch('x', date)), expected.$2);
      });
    });

    test('expired is never reported as valid', () {
      for (var d = -30; d <= 0; d++) {
        expect(ExpiryService.statusForDays(d), ExpiryStatus.expired);
      }
    });

    test('invalid expiry date is treated as expired', () {
      expect(service.statusOf(batch('x', 'not-a-date')), ExpiryStatus.expired);
      expect(service.statusOf(batch('x', '2026-02-31')), ExpiryStatus.expired);
    });
  });

  group('calendar-day accuracy', () {
    test('time of day does not change the result', () {
      for (final h in [0, 1, 12, 23]) {
        final s = ExpiryService(
          todayProvider: () => DateTime.utc(2026, 11, 10, h, 59, 59),
        );
        expect(s.remainingDays('2026-11-11'), 1);
      }
    });

    test('works across DST/month/year boundaries', () {
      final s = ExpiryService(todayProvider: () => DateTime.utc(2026, 12, 30));
      expect(s.remainingDays('2027-01-02'), 3);
      final s2 = ExpiryService(todayProvider: () => DateTime.utc(2026, 3, 27));
      expect(s2.remainingDays('2026-03-29'), 2);
      expect(s2.remainingDays('2026-04-03'), 7);
    });

    test('businessToday returns a date-only UTC value', () {
      final t = ExpiryService.businessToday();
      expect(t.isUtc, isTrue);
      expect(t.hour, 0);
      expect(t.minute, 0);
    });
  });

  group('separate batches & counts (Scenario 3)', () {
    final batches = [
      batch('Milk', '2026-11-20', supplier: 'A'),
      batch('Milk', '2026-11-25', supplier: 'A'), // same product, same supplier
      batch(
        'Milk',
        '2026-11-20',
        supplier: 'B',
      ), // same product, other supplier
      batch('Juice', '2026-11-12', supplier: 'B'), // 2 days -> urgent
      batch('Water', '2026-11-15', supplier: 'B'), // 5 days -> soon
      batch('Old', '2026-11-01', supplier: 'C'), // expired
    ];

    test('batches are never merged', () {
      expect(service.counts(batches).total, 6);
      expect(service.sortByExpiry(batches).length, 6);
    });

    test('counts per status', () {
      final c = service.counts(batches);
      expect(c.valid, 3);
      expect(c.expiringSoon, 1);
      expect(c.urgent, 1);
      expect(c.expired, 1);
      expect(c.needAttention, 3);
    });

    test('each batch has its own status', () {
      expect(service.statusOf(batches[0]), ExpiryStatus.valid);
      expect(service.statusOf(batches[1]), ExpiryStatus.valid);
      expect(service.remainingDays('2026-11-20'), 10);
      expect(service.remainingDays('2026-11-25'), 15);
    });

    test('alerts: only non-valid, most urgent first, nearest date first', () {
      final alerts = service.alerts(batches);
      expect(alerts.map((b) => b.productName), ['Old', 'Juice', 'Water']);
    });

    test('sorted by nearest expiry', () {
      final sorted = service.sortByExpiry(batches);
      expect(sorted.first.productName, 'Old');
      expect(sorted.last.expiryDate, '2026-11-25');
    });
  });

  group('IsoDate', () {
    test('format/parse round trip', () {
      expect(IsoDate.format(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
      expect(IsoDate.parse('2026-03-05'), DateTime.utc(2026, 3, 5));
      expect(IsoDate.parse('2026-3-5'), isNull);
      expect(IsoDate.parse(null), isNull);
    });
  });

  group('ProductValidator', () {
    test('name', () {
      expect(ProductValidator.name(''), isNotNull);
      expect(ProductValidator.name('   '), isNotNull);
      expect(ProductValidator.name('Milk'), isNull);
    });
    test('quantity must be a positive integer', () {
      expect(ProductValidator.quantity('0'), isNotNull);
      expect(ProductValidator.quantity('-3'), isNotNull);
      expect(ProductValidator.quantity('2.5'), isNotNull);
      expect(ProductValidator.quantity('abc'), isNotNull);
      expect(ProductValidator.quantity(''), isNotNull);
      expect(ProductValidator.quantity('10'), isNull);
    });
    test('production date cannot be after expiry date', () {
      expect(ProductValidator.dates('2026-11-10', '2026-11-01'), isNotNull);
      expect(ProductValidator.dates('2026-11-01', '2026-11-10'), isNull);
      expect(ProductValidator.dates('2026-11-01', '2026-11-01'), isNull);
      expect(ProductValidator.dates(null, '2026-11-01'), isNotNull);
      expect(ProductValidator.dates('2026-11-01', null), isNotNull);
    });
  });

  group('InviteCode', () {
    test('is random, 8 chars, unambiguous alphabet', () {
      final codes = {for (var i = 0; i < 500; i++) InviteCode.generate()};
      expect(codes.length, 500);
      for (final c in codes) {
        expect(c.length, 8);
        expect(RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(c), isTrue);
      }
    });
    test('normalize/pretty', () {
      expect(InviteCode.normalize(' abcd-ef 23 '), 'ABCDEF23');
      expect(InviteCode.pretty('ABCDEF23'), 'ABCD-EF23');
    });
  });
}
