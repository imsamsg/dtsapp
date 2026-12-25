import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/remembered_warehouse_storage.dart';

/// Warehouse shown in the header switcher and used to filter list screens.
/// `null` means "all warehouses". Seeded from the remembered default.
final currentWarehouseProvider = StateProvider<String?>(
  (ref) => ref.watch(rememberedWarehouseStorageProvider).asData?.value.read(),
);
