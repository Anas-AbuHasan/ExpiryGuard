import 'package:expiry_guard/services/product_barcode_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  group('product barcode parsing', () {
    test('accepts a standard EAN barcode unchanged', () {
      expect(
        parseProductBarcode(BarcodeFormat.ean13, '6258883332136'),
        '6258883332136',
      );
    });

    test('extracts GTIN from a GS1-128 barcode', () {
      expect(
        parseProductBarcode(
          BarcodeFormat.code128,
          ']C101095060001343521725010110LOT123',
        ),
        '09506000134352',
      );
    });

    test('extracts GTIN from a GS1 DataMatrix', () {
      expect(
        parseProductBarcode(
          BarcodeFormat.dataMatrix,
          ']d201095060001343521725010110LOT123',
        ),
        '09506000134352',
      );
    });

    test('accepts GS1 Digital Link QR and rejects ordinary website QR', () {
      expect(
        parseProductBarcode(
          BarcodeFormat.qrCode,
          'https://id.gs1.org/01/09506000134352/10/LOT123',
        ),
        '09506000134352',
      );
      expect(
        parseProductBarcode(BarcodeFormat.qrCode, 'https://einasia.ps/product'),
        isNull,
      );
    });
  });
}
