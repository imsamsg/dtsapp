import 'package:flutter/material.dart';
import '../../domain/entities/product.dart';
import 'book_lookup_dialog.dart';
import 'book_review_sheet.dart';

/// Only books and magazines are in the online sources, and saving book details
/// on another product would create a book record for it.
bool canLookUpBook(Product product) =>
    const {'BOOK', 'MAGAZINE'}.contains(product.productTypeCode) ||
    product.isbn13.isNotEmpty ||
    product.author.isNotEmpty;

/// Globe on the cover that fetches the details from Google Books or ISBNdb.
class BookLookupButton extends StatelessWidget {
  const BookLookupButton({super.key, required this.product});

  final Product product;

  Future<void> _lookUp(BuildContext context) async {
    final match = await showBookLookup(context, product);
    if (match == null || !context.mounted) return;
    await showBookReview(context, product: product, match: match);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('book_lookup'),
    tooltip: 'Get book details online',
    visualDensity: VisualDensity.compact,
    style: IconButton.styleFrom(backgroundColor: const Color(0xB3192137), foregroundColor: Colors.white),
    icon: const Icon(Icons.language_rounded, size: 18),
    onPressed: () => _lookUp(context),
  );
}
