import 'package:mobile_scanner/mobile_scanner.dart';

const productBarcodeFormats = <BarcodeFormat>[
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  BarcodeFormat.codabar,
  BarcodeFormat.dataMatrix,
  BarcodeFormat.dataBar,
  BarcodeFormat.dataBarExpanded,
  BarcodeFormat.dataBarLimited,
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.itf2of5,
  BarcodeFormat.itf2of5WithChecksum,
  BarcodeFormat.itf14,
  BarcodeFormat.qrCode,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
];

const _linearBarcodeFormats = <BarcodeFormat>{
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  BarcodeFormat.codabar,
  BarcodeFormat.dataBar,
  BarcodeFormat.dataBarExpanded,
  BarcodeFormat.dataBarLimited,
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.itf2of5,
  BarcodeFormat.itf2of5WithChecksum,
  BarcodeFormat.itf14,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
};

String? parseProductBarcode(BarcodeFormat format, String? rawValue) {
  final value = rawValue?.trim();
  if (value == null || value.isEmpty || value.length > 128) return null;

  final gtin = _extractGs1Gtin(value);
  if (gtin != null) return gtin;

  if (!_linearBarcodeFormats.contains(format)) return null;

  final uri = Uri.tryParse(value);
  if (uri != null &&
      (uri.scheme == 'http' ||
          uri.scheme == 'https' ||
          value.startsWith('//'))) {
    return null;
  }
  return value;
}

String? _extractGs1Gtin(String value) {
  final gs1Value = value
      .replaceFirst(RegExp(r'^\](?:C1|d2|Q3)', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^\u001d+'), '');
  final uri = Uri.tryParse(gs1Value);
  if (uri != null && uri.hasScheme) {
    if ((uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.toLowerCase() != 'id.gs1.org') {
      return null;
    }
    final segments = uri.pathSegments;
    for (var index = 0; index + 1 < segments.length; index++) {
      if (segments[index] == '01' && _isValidGtin14(segments[index + 1])) {
        return segments[index + 1];
      }
    }
    return null;
  }

  final parenthesized = RegExp(r'\(01\)(\d{14})').firstMatch(gs1Value);
  if (parenthesized != null && _isValidGtin14(parenthesized.group(1)!)) {
    return parenthesized.group(1);
  }

  final plain = RegExp(r'^01(\d{14})').firstMatch(gs1Value);
  if (plain != null && _isValidGtin14(plain.group(1)!)) {
    return plain.group(1);
  }
  return null;
}

bool _isValidGtin14(String value) {
  if (!RegExp(r'^\d{14}$').hasMatch(value)) return false;
  var sum = 0;
  for (var index = 12; index >= 0; index--) {
    sum += int.parse(value[index]) * (index.isEven ? 3 : 1);
  }
  final checkDigit = (10 - sum % 10) % 10;
  return checkDigit == int.parse(value[13]);
}
