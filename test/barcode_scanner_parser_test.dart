import 'package:fitfuel_ai/features/barcode/presentation/pages/barcode_scanner_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BarcodeScannerScreen.parseScannedCode', () {
    test('extracts direct numeric barcodes (EAN-8, EAN-13, UPC-A)', () {
      final ean13 =
          _parse('3017620422003'); // Nutella
      expect(ean13.barcode, '3017620422003');
      expect(ean13.searchQuery, isNull);

      final ean8 = _parse('12345678');
      expect(ean8.barcode, '12345678');
      expect(ean8.searchQuery, isNull);
    });

    test('extracts GS1 Application Identifier prefix barcodes', () {
      final gs1Paren = _parse('(01)05449000000996');
      expect(gs1Paren.barcode, '05449000000996');
      expect(gs1Paren.searchQuery, isNull);

      final gs1Plain = _parse('0105449000000996');
      expect(gs1Plain.barcode, '05449000000996');
      expect(gs1Plain.searchQuery, isNull);
    });

    test('extracts barcode from URL query parameter', () {
      final urlWithQuery =
          _parse('https://world.openfoodfacts.org?code=5449000000996');
      expect(urlWithQuery.barcode, '5449000000996');
      expect(urlWithQuery.searchQuery, isNull);
    });

    test('extracts barcode from URL path segment', () {
      final urlWithPath =
          _parse('https://world.openfoodfacts.org/product/3017620422003/nutella');
      expect(urlWithPath.barcode, '3017620422003');
      expect(urlWithPath.searchQuery, isNull);
    });

    test('extracts barcode embedded inside text label', () {
      final embedded = _parse('Product Code: 7622210286383 (Oreo)');
      expect(embedded.barcode, '7622210286383');
      expect(embedded.searchQuery, isNull);
    });

    test('falls back to search query for non-numeric QR codes', () {
      final textQr = _parse('Grilled Chicken Breast with Brown Rice');
      expect(textQr.barcode, isNull);
      expect(textQr.searchQuery, 'Grilled Chicken Breast with Brown Rice');
    });

    test('returns nulls for empty or whitespace-only strings', () {
      final empty = _parse('   ');
      expect(empty.barcode, isNull);
      expect(empty.searchQuery, isNull);
    });
  });
}

({String? barcode, String? searchQuery}) _parse(String raw) =>
    BarcodeScannerScreen.parseScannedCode(raw);
