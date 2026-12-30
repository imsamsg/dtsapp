import 'package:dtsretail_app/core/services/barcode_recognition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  const a = Barcode(rawValue: '1234567890128', format: BarcodeFormat.ean13, size: Size(200, 100));
  const b = Barcode(rawValue: '9789814794534', format: BarcodeFormat.ean13, size: Size(400, 200));

  test('rejects malformed retail checksums but preserves company labels', () {
    expect(isValidCameraBarcode(a), isTrue);
    expect(isValidCameraBarcode(const Barcode(rawValue: '1234567890129', format: BarcodeFormat.ean13)), isFalse);
    expect(isValidCameraBarcode(const Barcode(rawValue: '123', format: BarcodeFormat.ean13)), isFalse);
    expect(isValidCameraBarcode(const Barcode(rawValue: '12345670', format: BarcodeFormat.ean8)), isTrue);
    expect(isValidCameraBarcode(const Barcode(rawValue: '036000291452', format: BarcodeFormat.upcA)), isTrue);
    expect(bestBarcode([const Barcode(rawValue: 'SKU-0001', format: BarcodeFormat.code128)]), 'SKU-0001');
  });

  test('requires a second consistent detection and rearms after a gap', () {
    var now = DateTime(2026);
    final recognition = BarcodeRecognition(now: () => now);
    expect(recognition.observe([a, a]), isNull);
    now = now.add(const Duration(milliseconds: 200));
    expect(recognition.observe([a]), a.rawValue);
    now = now.add(const Duration(seconds: 1));
    expect(recognition.observe([a]), isNull);
    now = now.add(const Duration(seconds: 3));
    expect(recognition.observe([a]), isNull);
    now = now.add(const Duration(milliseconds: 200));
    expect(recognition.observe([a]), a.rawValue);
  });

  test('a change of winner or pause resets unaccepted observations', () {
    final recognition = BarcodeRecognition();
    expect(recognition.observe([a]), isNull);
    expect(recognition.observe([b]), isNull);
    expect(recognition.observe([a]), isNull);
    recognition.resetPending();
    expect(recognition.observe([a]), isNull);
    expect(recognition.observe([a]), a.rawValue);
  });

  test('accepted code remains latched while visible behind a larger code', () {
    var now = DateTime(2026);
    final recognition = BarcodeRecognition(now: () => now);
    recognition.observe([a]);
    expect(recognition.observe([a]), a.rawValue);
    for (var i = 0; i < 6; i++) {
      now = now.add(const Duration(milliseconds: 800));
      recognition.observe([a, b]);
    }
    expect(recognition.observe([a]), isNull);
    expect(recognition.observe([a]), isNull);
  });
}
