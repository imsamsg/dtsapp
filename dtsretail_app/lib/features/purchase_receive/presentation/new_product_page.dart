import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/photo_picker.dart';
import '../../../core/widgets/photo_sheets.dart';
import '../../../shared/widgets/app_components.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../../product/presentation/providers/product_insights_providers.dart';
import '../data/book_lookup.dart';
import '../data/receive_repository.dart';
import '../domain/scanned_invoice.dart';
import 'charge_sheet.dart';

/// Who is adding the product, from which supplier, at what invoice price.
typedef NewProductContext = ({
  String companyId,
  String userId,
  String suppCode,
  String currCode,
  String localCurrency,
  double exchRate,
});

/// Cost of one in the local currency: the line's nett amount divided by its
/// quantity, converted at the invoice rate. Null when either is missing.
double? costFromInvoice({double? amount, double? quantity, double? nettEach, required double exchRate}) {
  final each = amount != null && quantity != null && quantity > 0 ? amount / quantity : nettEach;
  if (each == null) return null;
  return (each * exchRate * 10000).round() / 10000;
}

/// Adds a scanned line that is not in the catalogue as a product: looks the
/// book up (Google Books, ISBNdb, in the order set for the company), takes the
/// selling price, works the cost out from nett ÷ qty, adds a picture, and
/// links the product to the supplier. Pops the new [ScanProduct].
class NewProductPage extends ConsumerStatefulWidget {
  const NewProductPage({super.key, required this.item, required this.context, this.price});

  final ScannedItem item;
  final NewProductContext context;

  /// The invoice price the user agreed, when they checked the line first.
  final InvoicePrice? price;

  @override
  ConsumerState<NewProductPage> createState() => _NewProductPageState();
}

enum _Lookup { running, found, notFound, off, failed }

class _NewProductPageState extends ConsumerState<NewProductPage> {
  late final InvoicePrice _price = widget.price ?? widget.item.price;
  late final _title = TextEditingController(text: widget.item.description);
  late final _barcode = TextEditingController(text: widget.item.code);
  final _author = TextEditingController();
  final _publisher = TextEditingController();
  final _sellPrice = TextEditingController();
  late final _cost = TextEditingController(text: _costText());
  String _type = 'BOOK';

  _Lookup _lookup = _Lookup.running;
  String _lookupNote = '';
  BookInfo? _book;

  /// The picture to save: a photo taken here, or else the cover found.
  PickedPhoto? _photo;
  bool _useCover = true;

  bool _saving = false;
  String? _error;

  NewProductContext get _ctx => widget.context;

  String _costText() {
    final cost = costFromInvoice(
      amount: widget.item.amount,
      quantity: widget.item.quantity,
      nettEach: _price.nett,
      exchRate: _ctx.exchRate,
    );
    return cost == null ? '' : cost.toStringAsFixed(cost * 100 == (cost * 100).roundToDouble() ? 2 : 4);
  }

  @override
  void initState() {
    super.initState();
    _runLookup();
  }

  @override
  void dispose() {
    for (final c in [_title, _barcode, _author, _publisher, _sellPrice, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _runLookup() async {
    final query = widget.item.code.isNotEmpty ? widget.item.code : widget.item.description;
    if (query.trim().isEmpty) {
      setState(() {
        _lookup = _Lookup.notFound;
        _lookupNote = 'Nothing was read to look up. Enter the details.';
      });
      return;
    }
    setState(() => _lookup = _Lookup.running);
    final lookup = ref.read(bookLookupProvider);
    try {
      final order = await lookup.order(_ctx.companyId);
      if (order.isEmpty) {
        if (mounted) {
          setState(() {
            _lookup = _Lookup.off;
            _lookupNote = 'Book lookup is switched off for this company. Enter the details.';
          });
        }
        return;
      }
      final result = await lookup.lookup(_ctx.companyId, query);
      if (!mounted) return;
      final names = [for (final s in order) bookSourceNames[s] ?? s];
      final book = result.book;
      if (book == null) {
        final allFailed = result.failed.length == order.length;
        setState(() {
          _lookup = allFailed ? _Lookup.failed : _Lookup.notFound;
          _lookupNote = allFailed
              ? 'Could not reach ${names.join(' or ')}. Enter the details.'
              : 'Not found on ${names.join(' or ')}. Enter the details.';
        });
        return;
      }
      setState(() {
        _book = book;
        _lookup = _Lookup.found;
        _lookupNote = isbnOf(query) == null
            ? 'Found a book with this title on ${book.sourceName}. Check it is the right one.'
            : 'Found on ${book.sourceName}.';
        if (book.title.isNotEmpty) _title.text = book.title;
        if (book.authors.isNotEmpty) _author.text = book.authors.join(', ');
        if (book.publisher.isNotEmpty) _publisher.text = book.publisher;
        final isbn = book.isbn13.isNotEmpty ? book.isbn13 : book.isbn10;
        if (isbn.isNotEmpty && isbnOf(_barcode.text) == null) _barcode.text = isbn;
        if (book.listPrice != null && book.listPrice! > 0 && book.currency == _ctx.localCurrency && _sellPrice.text.isEmpty) {
          _sellPrice.text = book.listPrice!.toStringAsFixed(2);
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _lookup = _Lookup.failed;
          _lookupNote = 'Lookup failed: $error. Enter the details.';
        });
      }
    }
  }

  Future<void> _takePicture() async {
    final source = await showPhotoSourceSheet(context, title: 'Product picture');
    if (source == null || !mounted) return;
    try {
      final photo = await ref.read(photoPickerProvider)(context, source, maxSide: 1200, quality: 80);
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not get a picture: $error');
    }
  }

  String? get _coverUrl => _useCover && (_book?.imageUrl.isNotEmpty ?? false) ? _book!.imageUrl : null;

  Future<void> _add() async {
    final price = double.tryParse(_sellPrice.text.trim());
    final cost = double.tryParse(_cost.text.trim());
    if (_title.text.trim().isEmpty || price == null || price < 0 || cost == null || cost < 0) {
      setState(() => _error = 'Enter a title, the selling price and the cost.');
      return;
    }
    final picture = _photo != null ? 'Photo taken' : _coverUrl != null ? 'Cover from ${_book!.sourceName}' : 'None';
    final money = '${_ctx.localCurrency} ';
    final confirmed = await showAppDialog<bool>(
      context,
      icon: Icons.add_box_outlined,
      title: 'Add this product?',
      message: 'It is saved to the catalogue now and linked to this supplier.',
      summary: [
        ('Title', _title.text.trim()),
        if (_barcode.text.trim().isNotEmpty) ('Barcode', _barcode.text.trim()),
        ('Selling price', '$money${formatAmount(price)}'),
        ('Cost', '$money${_cost.text.trim()}'),
        ('Picture', picture),
      ],
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
          child: const Text('Add product'),
        ),
        TintedButton(label: 'Not yet', onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
      ],
    );
    if (confirmed != true || !mounted) return;
    await _save(price, cost);
  }

  Future<void> _save(double price, double cost) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(receiveRepositoryProvider);
    try {
      final code = await repo.nextProductCode(_ctx.companyId);
      // The picture is stored first, so the product is saved with it. A failed
      // upload does not stop the product: the picture can be added later.
      String? image;
      String? pictureProblem;
      try {
        if (_photo case final photo?) {
          image = await repo.uploadProductPhoto(_ctx.companyId, _type, code, photo.bytes, photo.name);
        } else if (_coverUrl case final url?) {
          image = await repo.uploadProductImageFrom(_ctx.companyId, _type, code, url);
        }
      } catch (error) {
        pictureProblem = '$error';
      }
      double rate;
      try {
        rate = await ref.read(gstRateProvider(_ctx.companyId).future) ?? 0;
      } catch (_) {
        rate = 0;
      }
      final barcode = _barcode.text.trim();
      final isbn = isbnOf(barcode);
      final book = _book;
      final unit = _price.unitPrice;
      await repo.createProduct({
        'companyId': _ctx.companyId,
        'productTypeCode': _type,
        'productCode': code,
        'productTitle': _title.text.trim(),
        if (barcode.isNotEmpty) 'productBarcode': barcode,
        if (_author.text.trim().isNotEmpty) 'productAuthor': _author.text.trim(),
        if (_publisher.text.trim().isNotEmpty) 'productBrand': _publisher.text.trim(),
        if (isbn != null && isbn.length == 13) 'productIsbn13': isbn,
        if (isbn != null && isbn.length == 10) 'productIsbn10': isbn,
        if (book != null && book.isbn10.isNotEmpty && isbn?.length != 10) 'productIsbn10': book.isbn10,
        if (book != null && book.pageCount > 0) 'pages': book.pageCount,
        if (book != null) 'lookupSource': book.source,
        'productCost': cost,
        'productPriceWgst': price,
        'productPriceWogst': double.parse((price * 100 / (100 + rate)).toStringAsFixed(2)),
        'gstYN': rate > 0,
        'enableyn': true,
        'newYN': true,
        'prodImage': ?image,
        'suppliers': [
          {
            'suppCode': _ctx.suppCode,
            'defaultYN': true,
            'suppPrice': ?unit,
            'discInd': '%',
            'discVal': _price.discountPercent,
          },
        ],
      }, _ctx.userId);
      if (!mounted) return;
      if (pictureProblem != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Product $code added, but its picture was not saved: $pictureProblem')),
        );
      }
      Navigator.of(context).pop(ScanProduct(
        productTypeCode: _type,
        productCode: code,
        title: _title.text.trim(),
        barcode: barcode,
        imageUrl: image,
        price: price,
      ));
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Not added: $error';
        });
      }
    }
  }

  Widget _statusCard() {
    final (tone, icon) = switch (_lookup) {
      _Lookup.running => (AppTone.info, Icons.travel_explore_rounded),
      _Lookup.found => (AppTone.success, Icons.check_circle_rounded),
      _Lookup.notFound => (AppTone.warning, Icons.search_off_rounded),
      _Lookup.off => (AppTone.neutral, Icons.toggle_off_outlined),
      _Lookup.failed => (AppTone.danger, Icons.cloud_off_rounded),
    };
    return BannerCard(
      key: const Key('lookup_status'),
      tone: tone,
      icon: icon,
      title: _lookup == _Lookup.running ? 'Looking up ${widget.item.code.isNotEmpty ? widget.item.code : 'the title'}…' : _lookupNote,
    );
  }

  Widget _picture() {
    final t = context.tokens;
    final photo = _photo;
    final cover = _coverUrl;
    final Widget preview = photo != null
        ? Image.memory(Uint8List.fromList(photo.bytes), fit: BoxFit.cover)
        : cover != null
        ? Image.network(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: t.muted))
        : Icon(Icons.image_outlined, size: 32, color: t.muted);
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Container(width: 72, height: 96, color: t.fill, alignment: Alignment.center, child: preview),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                photo != null ? 'Photo taken' : cover != null ? 'Cover from ${_book!.sourceName}' : 'No picture',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TintedButton(
                label: photo == null ? 'Take or choose a picture' : 'Change the picture',
                icon: Icons.photo_camera_outlined,
                height: 40,
                onPressed: _saving ? null : _takePicture,
              ),
              if (photo != null || cover != null)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          if (photo != null) {
                            _photo = null;
                          } else {
                            _useCover = false;
                          }
                        }),
                  child: const Text('Remove picture'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = widget.item;
    final nett = item.amount;
    final qty = item.quantity;
    final costHelp = nett != null && qty != null && qty > 0
        ? 'Nett ${_ctx.currCode} ${formatAmount(nett)} ÷ qty ${formatQuantity(qty)}'
              '${_ctx.exchRate == 1 ? '' : ' × rate ${_ctx.exchRate}'}'
        : _price.nett == null
        ? 'No price was read: enter the cost'
        : 'Nett price each${_ctx.exchRate == 1 ? '' : ' × rate ${_ctx.exchRate}'}';
    return Scaffold(
      appBar: AppBar(title: const Text('New product')),
      body: AbsorbPointer(
        absorbing: _saving,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _statusCard(),
            if (_lookup == _Lookup.notFound || _lookup == _Lookup.failed)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: _runLookup, icon: const Icon(Icons.refresh_rounded), label: const Text('Look up again')),
              ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'BOOK', label: Text('Book')),
                ButtonSegment(value: 'MAGAZINE', label: Text('Magazine')),
              ],
              selected: {_type},
              onSelectionChanged: (value) => setState(() => _type = value.first),
            ),
            const SizedBox(height: 12),
            TextField(key: const Key('new_title'), controller: _title, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 10),
            TextField(controller: _author, decoration: const InputDecoration(labelText: 'Author')),
            const SizedBox(height: 10),
            TextField(controller: _publisher, decoration: const InputDecoration(labelText: 'Publisher')),
            const SizedBox(height: 10),
            TextField(controller: _barcode, decoration: const InputDecoration(labelText: 'Barcode / ISBN')),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('new_price'),
                    controller: _sellPrice,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(
                      labelText: 'Selling price incl. GST',
                      prefixText: '${_ctx.localCurrency} ',
                      helperText: _book?.listPrice != null && _book!.listPrice! > 0
                          ? 'List price ${_book!.currency} ${formatAmount(_book!.listPrice!)}'
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('new_cost'),
                    controller: _cost,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(
                      labelText: 'Cost',
                      prefixText: '${_ctx.localCurrency} ',
                      helperText: costHelp,
                      helperMaxLines: 2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _picture(),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: t.dangerFg)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: _saving
              ? const Center(heightFactor: 1.5, child: CircularProgressIndicator())
              : FilledButton(key: const Key('new_add'), onPressed: _add, child: const Text('Add product')),
        ),
      ),
    );
  }
}
