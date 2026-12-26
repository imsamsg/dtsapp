import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/product.dart';
import '../pages/product_edit_page.dart';
import 'product_tabs.dart';

/// Parts of a product that are shown and edited on their own.
enum ProductSection {
  image('Image', Icons.image_outlined),
  basics('Title and codes', Icons.tag_rounded),
  details('Main info', Icons.info_outline_rounded),
  physical('Physical info', Icons.view_in_ar_outlined),
  pricing('Pricing', Icons.sell_outlined);

  const ProductSection(this.title, this.icon);
  final String title;
  final IconData icon;
}

class ProductSectionHeading extends StatelessWidget {
  const ProductSectionHeading({super.key, required this.section, required this.product});

  final ProductSection section;
  final Product product;

  @override
  Widget build(BuildContext context) => TabHeading(
    icon: section.icon,
    title: section.title,
    trailing: EditSectionButton(section: section, product: product),
  );
}

/// Pencil that opens only [section] for editing.
class EditSectionButton extends StatelessWidget {
  const EditSectionButton({super.key, required this.section, required this.product, this.onPicture = false});

  final ProductSection section;
  final Product product;

  /// Darker, to stay readable over a photo.
  final bool onPicture;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      key: Key('edit_${section.name}'),
      tooltip: 'Edit ${section.title.toLowerCase()}',
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: onPicture ? const Color(0xB3192137) : null,
        foregroundColor: onPicture ? Colors.white : t.primary,
      ),
      icon: const Icon(Icons.edit_outlined, size: 18),
      onPressed: () => showProductSectionEditor(context, product: product, section: section),
    );
  }
}
