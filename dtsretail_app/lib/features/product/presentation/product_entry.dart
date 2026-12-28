import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/barcode_scanner_service.dart';
import '../../../core/widgets/scanned_items_panel.dart';
import '../../../shared/widgets/added_items.dart';
import '../../../shared/widgets/app_toast.dart';
import '../domain/entities/product.dart';
import 'pages/product_picker_page.dart';
import 'providers/product_providers.dart';

/// The ways to add products to a stock document: the camera, a barcode typed
/// or sent by a hardware scanner, and the product search.
mixin ProductEntry<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// The one box that finds added items and new products.
  final entryController = TextEditingController();

  /// Title of the camera page.
  String get scanTitle;

  /// Barcodes of the items on the document.
  Iterable<String> get addedBarcodes;

  /// Adds one of [product], or one more when it is on the document already.
  ScannedItem addProduct(Product product);

  /// Shows why nothing was added.
  void showEntryProblem(String message);

  /// Keeps toasts above the bottom buttons.
  static const toastBottom = 76.0;

  @override
  void dispose() {
    entryController.dispose();
    super.dispose();
  }

  Future<void> scanProducts(String companyId) => ref
      .read(barcodeScannerServiceProvider)
      .scanMany(context, title: scanTitle, onCode: (code) => _addByBarcode(companyId, code));

  Future<ScanOutcome> _addByBarcode(String companyId, String barcode) async {
    try {
      final product = await ref.read(findProductByBarcodeUsecaseProvider)(companyId: companyId, barcode: barcode);
      if (!mounted) return const ScanOutcome.problem('This document is closed.');
      if (product == null) return ScanOutcome.problem('No product found for barcode $barcode');
      return ScanOutcome.item(addProduct(product));
    } catch (error) {
      return ScanOutcome.problem('Failed to look up product: $error');
    }
  }

  /// Enter in the box: adds a barcode, or else looks for the words beyond the
  /// document when no added item has them.
  Future<void> submitEntry(String companyId, {required bool hasMatches}) async {
    final text = entryController.text.trim();
    if (text.isEmpty) return;
    if (!isBarcode(text, addedBarcodes)) {
      if (!hasMatches) findProducts(companyId);
      return;
    }
    // Empty at once, so the next hardware scan starts clean.
    entryController.clear();
    final outcome = await _addByBarcode(companyId, text);
    if (!mounted) return;
    if (outcome.item case final item?) {
      showAppToast(
        context,
        title: item.qty == 1 ? 'Item added' : 'Item added · qty ${item.qty.toStringAsFixed(item.qty % 1 == 0 ? 0 : 1)}',
        message: item.title,
        bottom: toastBottom,
      );
    } else {
      showEntryProblem(outcome.problem!);
    }
  }

  /// Opens the product search with what was typed.
  void findProducts(String companyId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductPickerPage(
          companyId: companyId,
          initialSearch: entryController.text.trim(),
          onProductSelected: addProduct,
        ),
      ),
    );
  }
}
