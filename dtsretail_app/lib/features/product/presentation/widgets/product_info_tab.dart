import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import '../providers/product_insights_providers.dart';
import 'icon_field.dart';
import 'product_section.dart';

/// `1.5` instead of `1.50`, `2` instead of `2.0`.
String formatMeasure(double value) => value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

class ProductInfoTab extends ConsumerWidget {
  const ProductInfoTab({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// The description, or the bare code until it loads or when it is unknown.
    String describe(String table, String code) {
      if (code.isEmpty) return '';
      final args = (companyId: product.companyId, table: table, code: code);
      return ref.watch(codeDescriptionProvider(args)).valueOrNull ?? code;
    }

    final hasSize = product.length > 0 || product.width > 0 || product.height > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductSectionHeading(section: ProductSection.details, product: product),
              const SizedBox(height: 14),
              TwoColumns(
                children: [
                  IconField.text(
                    icon: Icons.category_outlined,
                    label: 'Category',
                    value: describe('productcategory', product.categoryCode),
                  ),
                  IconField.text(
                    icon: Icons.apartment_rounded,
                    label: 'Publisher',
                    value: describe('publisher', product.productBrand),
                  ),
                  IconField.text(icon: Icons.person_outline_rounded, label: 'Authors', value: product.author),
                  IconField.text(
                    icon: Icons.language_rounded,
                    label: 'Language',
                    value: describe('language', product.languageCode),
                  ),
                  IconField.text(
                    icon: Icons.attach_money_rounded,
                    label: 'Publication price',
                    value: product.publicationPrice == 0
                        ? ''
                        : '${product.publicationPrice.toStringAsFixed(2)} ${product.publicationCurrency}'.trim(),
                  ),
                  IconField.text(
                    icon: Icons.calendar_today_outlined,
                    label: 'Publication date',
                    value: product.publicationDate,
                  ),
                  IconField.text(icon: Icons.numbers_rounded, label: 'ISBN-13', value: product.isbn13),
                  IconField(icon: Icons.check_circle_outline_rounded, label: 'Status', child: _Status(product.status)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductSectionHeading(section: ProductSection.physical, product: product),
              const SizedBox(height: 14),
              TwoColumns(
                children: [
                  IconField.text(
                    icon: Icons.description_outlined,
                    label: 'Pages',
                    value: product.pages > 0 ? '${product.pages}' : '',
                  ),
                  IconField.text(
                    icon: Icons.bookmark_border_rounded,
                    label: 'Binding',
                    value: describe('binding', product.bindingCode),
                  ),
                  IconField.text(
                    icon: Icons.scale_outlined,
                    label: 'Weight',
                    value: product.weight > 0 ? '${formatMeasure(product.weight)} kg' : '',
                  ),
                  IconField.text(
                    icon: Icons.open_with_rounded,
                    label: 'Size L x W x H',
                    value: hasSize
                        ? '${[product.length, product.width, product.height].map(formatMeasure).join(' x ')} cm'
                        : '',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.status);

  final ProductStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (label, color) = switch (status) {
      ProductStatus.active => ('Active', t.successFg),
      ProductStatus.inactive => ('Inactive', t.muted),
      ProductStatus.discontinued => ('Discontinued', t.dangerFg),
    };
    return Text(
      label,
      style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700),
    );
  }
}
