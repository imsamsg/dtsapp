enum ProductMatchMode {
  startsWith('Starts with', 'STARTS'),
  contains('Contains', 'CONTAINS'),
  exact('Exact', 'EXACT');

  const ProductMatchMode(this.label, this.apiValue);
  final String label;
  final String apiValue;
}

enum ProductFilterStatus {
  active('Active', 'ACTIVE'),
  draft('Draft', 'DRAFT'),
  archived('Archived', 'ARCHIVED');

  const ProductFilterStatus(this.label, this.apiValue);
  final String label;
  final String apiValue;
}

/// Filter fields whose value is picked from a list held on the server.
enum ProductFilterField {
  productType('Type'),
  category('Category'),
  publisher('Publisher'),
  binding('Binding'),
  language('Language'),
  originCurrency('Origin currency'),
  supplier('Supplier');

  const ProductFilterField(this.label);
  final String label;
}

class ProductFilterOption {
  const ProductFilterOption({required this.code, this.description = ''});

  final String code;
  final String description;

  String get label => description.isEmpty ? code : description;

  @override
  bool operator ==(Object other) => other is ProductFilterOption && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// Field-by-field product search. A blank field means "Any"; the rest must
/// all match. [matchMode] applies to [code] and [title] only.
class ProductFilter {
  const ProductFilter({
    this.matchMode = ProductMatchMode.contains,
    this.code = '',
    this.title = '',
    this.options = const {},
    this.nettOnly = false,
    this.shopifyOnly = false,
    this.minPrice,
    this.maxPrice,
    this.status,
  });

  final ProductMatchMode matchMode;
  final String code;
  final String title;
  final Map<ProductFilterField, ProductFilterOption> options;
  final bool nettOnly;
  final bool shopifyOnly;
  final double? minPrice;
  final double? maxPrice;
  final ProductFilterStatus? status;

  /// One entry per field in use, with the filter that remains without it.
  List<({String label, ProductFilter without})> get active => [
    if (code.isNotEmpty) (label: _textLabel('Code', code), without: _copy(code: '')),
    if (title.isNotEmpty) (label: _textLabel('Title', title), without: _copy(title: '')),
    for (final field in ProductFilterField.values)
      if (options[field] case final option? when field != ProductFilterField.productType)
        (label: '${field.label}: ${option.label}', without: _copy(options: {...options}..remove(field))),
    if (minPrice != null || maxPrice != null)
      (
        label: _priceLabel,
        without: ProductFilter(
          matchMode: matchMode,
          code: code,
          title: title,
          options: options,
          nettOnly: nettOnly,
          shopifyOnly: shopifyOnly,
          status: status,
        ),
      ),
    if (nettOnly) (label: 'Nett price', without: _copy(nettOnly: false)),
    if (shopifyOnly) (label: 'On Shopify', without: _copy(shopifyOnly: false)),
    if (status != null)
      (
        label: status!.label,
        without: ProductFilter(
          matchMode: matchMode,
          code: code,
          title: title,
          options: options,
          nettOnly: nettOnly,
          shopifyOnly: shopifyOnly,
          minPrice: minPrice,
          maxPrice: maxPrice,
        ),
      ),
  ];

  String _textLabel(String field, String value) => switch (matchMode) {
    ProductMatchMode.startsWith => '$field starts with "$value"',
    ProductMatchMode.contains => '$field has "$value"',
    ProductMatchMode.exact => '$field is "$value"',
  };

  String get _priceLabel {
    String money(double value) => '\$${value.toStringAsFixed(2)}';
    if (minPrice == null) return 'Up to ${money(maxPrice!)}';
    if (maxPrice == null) return 'From ${money(minPrice!)}';
    return '${money(minPrice!)} – ${money(maxPrice!)}';
  }

  ProductFilter _copy({
    String? code,
    String? title,
    Map<ProductFilterField, ProductFilterOption>? options,
    bool? nettOnly,
    bool? shopifyOnly,
  }) {
    return ProductFilter(
      matchMode: matchMode,
      code: code ?? this.code,
      title: title ?? this.title,
      options: options ?? this.options,
      nettOnly: nettOnly ?? this.nettOnly,
      shopifyOnly: shopifyOnly ?? this.shopifyOnly,
      minPrice: minPrice,
      maxPrice: maxPrice,
      status: status,
    );
  }

  List<Object?> get _values => [
    matchMode,
    code,
    title,
    for (final field in ProductFilterField.values) options[field],
    nettOnly,
    shopifyOnly,
    minPrice,
    maxPrice,
    status,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! ProductFilter) return false;
    final mine = _values, theirs = other._values;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_values);
}
