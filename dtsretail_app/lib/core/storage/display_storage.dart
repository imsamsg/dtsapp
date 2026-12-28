import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_theme.dart';

/// How product search results are shown.
enum ProductView { list, cards }

/// Remembers on this device how the user likes the screens laid out.
class DisplayStorage {
  DisplayStorage(this._prefs);

  final SharedPreferences _prefs;
  static const _rowSize = 'row_size';
  static const _productView = 'product_view';
  static const _menuFolded = 'menu_folded';

  RowSize? readRowSize() => RowSize.values.asNameMap()[_prefs.getString(_rowSize)];
  Future<void> saveRowSize(RowSize size) => _prefs.setString(_rowSize, size.name);

  ProductView? readProductView() => ProductView.values.asNameMap()[_prefs.getString(_productView)];
  Future<void> saveProductView(ProductView view) => _prefs.setString(_productView, view.name);

  bool? readMenuFolded() => _prefs.getBool(_menuFolded);
  Future<void> saveMenuFolded(bool folded) => _prefs.setBool(_menuFolded, folded);
}

final displayStorageProvider = FutureProvider<DisplayStorage>(
  (ref) async => DisplayStorage(await SharedPreferences.getInstance()),
);

// Each starts from the last choice; the app saves the changes.

final rowSizeProvider = StateProvider<RowSize>(
  (ref) => ref.watch(displayStorageProvider).asData?.value.readRowSize() ?? RowSize.compact,
);

final productViewProvider = StateProvider<ProductView>(
  (ref) => ref.watch(displayStorageProvider).asData?.value.readProductView() ?? ProductView.list,
);

/// Whether the tablet menu is folded down to its icons.
final sideMenuFoldedProvider = StateProvider<bool>(
  (ref) => ref.watch(displayStorageProvider).asData?.value.readMenuFolded() ?? false,
);
