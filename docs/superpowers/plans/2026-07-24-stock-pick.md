# Stock Pick Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Stock Pick feature (search/list, read/edit/delete detail, create with item-adding via scan or `ProductPickerPage`), mirroring Stock Count's structure.

**Architecture:** New `stock_pick` feature module layered exactly like `stock_count` (entities → DTOs/mapper → datasource/repository → usecases/providers → pages/widgets). `Warehouse` + `WarehousePickerSheet` are promoted from `stock_count` into `shared/` as a prerequisite, since Stock Pick is a second real consumer of identical warehouse-selection behavior.

**Tech Stack:** Flutter, Riverpod, GoRouter, Dio, json_serializable.

## Global Constraints

- Backend base path: `/api/v1/inventory/stock-picks` (Dio client's base URL already includes `/api/v1`, so datasource calls use `/inventory/stock-picks/...`, matching the existing `stock_count`/`product` datasources).
- `StockPickController` responses are **unwrapped** (raw `Page<T>`/DTO JSON directly), same as `ProductController` — NOT wrapped in the `{success, data, message}` envelope `StockCountController` uses. Verified directly against `StockPickController.java`.
- Statuses: `OPEN`, `APPROVED`, `CLOSED` (confirmed against `StockPickServiceImpl.java`: default `OPEN`, `approveStockPick` sets `APPROVED`, `updateStockPickImportStatus` sets `CLOSED`).
- `type` is hardcoded to `"PDA"` on create — not a user-facing field.
- No backend status/concurrency guard exists on update or delete — the client is the only thing preventing mutation of a non-OPEN pick. Edit and Delete are both gated on `status == 'OPEN'` client-side.
- Out of scope: approve action, POS-terminal-linked endpoints (`getStockPickByTerminal`, `deleteTerminalStockPickItem`), import-selection flows.
- No backend changes.

---

### Task 1: Stock Pick domain entities, DTOs, and mapper

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/domain/entities/stock_pick_line.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/entities/stock_pick.dart`
- Create: `dtsretail_app/lib/features/stock_pick/data/models/stock_pick_line_dto.dart`
- Create: `dtsretail_app/lib/features/stock_pick/data/models/stock_pick_dto.dart`
- Create: `dtsretail_app/lib/features/stock_pick/data/mappers/stock_pick_mapper.dart`
- Test: `dtsretail_app/test/features/stock_pick/data/mappers/stock_pick_mapper_test.dart`

**Interfaces:**
- Produces: `StockPickLine(productCode, productTypeCode, productTitle, priceWithGst, cost, qty)`, `StockPick(companyId, branchId, stockPickId, status, whseCode, stockPickDate, totalItems, totalQty, totalNettPrice, totalNettCost, dateUpdated, lines)` with `bool get isOpen`, `StockPickSearchResult(items, totalElements, totalPages)`, `stockPickToCreateDto({companyId, branchId, whseCode, lines}) -> StockPickDto`.

- [ ] **Step 1: Write the entities**

```dart
// lib/features/stock_pick/domain/entities/stock_pick_line.dart
class StockPickLine {
  const StockPickLine({
    required this.productCode,
    required this.productTypeCode,
    required this.productTitle,
    required this.priceWithGst,
    required this.cost,
    required this.qty,
  });

  final String productCode;
  final String productTypeCode;
  final String productTitle;
  final double priceWithGst;
  final double cost;
  final double qty;
}
```

```dart
// lib/features/stock_pick/domain/entities/stock_pick.dart
import 'stock_pick_line.dart';

class StockPick {
  const StockPick({
    required this.companyId,
    required this.branchId,
    required this.stockPickId,
    required this.status,
    required this.whseCode,
    required this.stockPickDate,
    required this.totalItems,
    required this.totalQty,
    required this.totalNettPrice,
    required this.totalNettCost,
    required this.dateUpdated,
    required this.lines,
  });

  final String companyId;
  final String branchId;
  final String stockPickId;
  final String status;
  final String whseCode;
  final String stockPickDate;
  final int totalItems;
  final double totalQty;
  final double totalNettPrice;
  final double totalNettCost;
  final String dateUpdated;
  final List<StockPickLine> lines;

  bool get isOpen => status == 'OPEN';
}

class StockPickSearchResult {
  const StockPickSearchResult({required this.items, required this.totalElements, required this.totalPages});

  final List<StockPick> items;
  final int totalElements;
  final int totalPages;
}
```

- [ ] **Step 2: Write the DTOs**

```dart
// lib/features/stock_pick/data/models/stock_pick_line_dto.dart
import 'package:json_annotation/json_annotation.dart';

part 'stock_pick_line_dto.g.dart';

@JsonSerializable()
class StockPickLineDto {
  StockPickLineDto({
    required this.productCode,
    required this.prodType,
    this.productTitle,
    this.priceWgst,
    this.unitCost,
    required this.qty,
  });

  final String productCode;
  final String prodType;
  final String? productTitle;
  final double? priceWgst;
  final double? unitCost;
  final double qty;

  factory StockPickLineDto.fromJson(Map<String, dynamic> json) => _$StockPickLineDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockPickLineDtoToJson(this);
}
```

```dart
// lib/features/stock_pick/data/models/stock_pick_dto.dart
import 'package:json_annotation/json_annotation.dart';
import 'stock_pick_line_dto.dart';

part 'stock_pick_dto.g.dart';

@JsonSerializable()
class StockPickDto {
  StockPickDto({
    required this.companyId,
    required this.branchId,
    this.stockPickId,
    this.type,
    this.stockPickDate,
    required this.status,
    required this.whseCode,
    this.totalItems,
    this.totalQty,
    this.totalNettPrice,
    this.totalNettCost,
    this.dateUpdated,
    this.details,
  });

  final String companyId;
  final String branchId;
  final String? stockPickId;
  final String? type;
  final String? stockPickDate;
  final String status;
  final String whseCode;
  final int? totalItems;
  final double? totalQty;
  final double? totalNettPrice;
  final double? totalNettCost;
  final String? dateUpdated;
  final List<StockPickLineDto>? details;

  factory StockPickDto.fromJson(Map<String, dynamic> json) => _$StockPickDtoFromJson(json);
  Map<String, dynamic> toJson() => _$StockPickDtoToJson(this);
}

@JsonSerializable()
class StockPickSearchResponseDto {
  StockPickSearchResponseDto({required this.content, required this.totalElements, required this.totalPages});

  final List<StockPickDto> content;
  final int totalElements;
  final int totalPages;

  factory StockPickSearchResponseDto.fromJson(Map<String, dynamic> json) => _$StockPickSearchResponseDtoFromJson(json);
}
```

- [ ] **Step 3: Write the mapper**

```dart
// lib/features/stock_pick/data/mappers/stock_pick_mapper.dart
import '../models/stock_pick_dto.dart';
import '../models/stock_pick_line_dto.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/entities/stock_pick_line.dart';

extension StockPickLineDtoMapper on StockPickLineDto {
  StockPickLine toDomain() {
    return StockPickLine(
      productCode: productCode,
      productTypeCode: prodType,
      productTitle: productTitle ?? '',
      priceWithGst: priceWgst ?? 0,
      cost: unitCost ?? 0,
      qty: qty,
    );
  }

  static StockPickLineDto fromDomain(StockPickLine line) {
    return StockPickLineDto(
      productCode: line.productCode,
      prodType: line.productTypeCode,
      productTitle: line.productTitle,
      priceWgst: line.priceWithGst,
      unitCost: line.cost,
      qty: line.qty,
    );
  }
}

extension StockPickDtoMapper on StockPickDto {
  StockPick toDomain() {
    return StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId ?? '',
      status: status,
      whseCode: whseCode,
      stockPickDate: stockPickDate ?? '',
      totalItems: totalItems ?? (details?.length ?? 0),
      totalQty: totalQty ?? 0,
      totalNettPrice: totalNettPrice ?? 0,
      totalNettCost: totalNettCost ?? 0,
      dateUpdated: dateUpdated ?? '',
      lines: (details ?? const []).map((d) => d.toDomain()).toList(),
    );
  }
}

extension StockPickSearchResponseDtoMapper on StockPickSearchResponseDto {
  StockPickSearchResult toDomain() {
    return StockPickSearchResult(
      items: content.map((dto) => dto.toDomain()).toList(),
      totalElements: totalElements,
      totalPages: totalPages,
    );
  }
}

StockPickDto stockPickToCreateDto({
  required String companyId,
  required String branchId,
  required String whseCode,
  required List<StockPickLine> lines,
}) {
  return StockPickDto(
    companyId: companyId,
    branchId: branchId,
    type: 'PDA',
    status: 'OPEN',
    whseCode: whseCode,
    details: lines.map(StockPickLineDtoMapper.fromDomain).toList(),
  );
}
```

- [ ] **Step 4: Write the mapper test**

```dart
// test/features/stock_pick/data/mappers/stock_pick_mapper_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/data/models/stock_pick_dto.dart';
import 'package:dtsretail_app/features/stock_pick/data/models/stock_pick_line_dto.dart';
import 'package:dtsretail_app/features/stock_pick/data/mappers/stock_pick_mapper.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';

void main() {
  test('StockPickDto.toDomain maps header and line items', () {
    final dto = StockPickDto(
      companyId: 'BAS',
      branchId: 'BAS1',
      stockPickId: 'IP0001',
      type: 'PDA',
      stockPickDate: '2026-07-24',
      status: 'OPEN',
      whseCode: 'BBPOS',
      totalItems: 1,
      totalQty: 10.0,
      totalNettPrice: 299.0,
      totalNettCost: 130.8,
      dateUpdated: '2026-07-24T10:00:00',
      details: [
        StockPickLineDto(
          productCode: '2007786553',
          prodType: 'BOOK',
          productTitle: 'Test Product',
          priceWgst: 29.9,
          unitCost: 13.08,
          qty: 10.0,
        ),
      ],
    );

    final domain = dto.toDomain();

    expect(domain.stockPickId, 'IP0001');
    expect(domain.isOpen, isTrue);
    expect(domain.lines, hasLength(1));
    expect(domain.lines.first.productTitle, 'Test Product');
  });

  test('stockPickToCreateDto builds a create-ready DTO with PDA type and OPEN status', () {
    final dto = stockPickToCreateDto(
      companyId: 'BAS',
      branchId: 'BAS1',
      whseCode: 'BBPOS',
      lines: const [
        StockPickLine(
          productCode: '2007786553',
          productTypeCode: 'BOOK',
          productTitle: 'Test Product',
          priceWithGst: 29.9,
          cost: 13.08,
          qty: 10,
        ),
      ],
    );

    expect(dto.type, 'PDA');
    expect(dto.status, 'OPEN');
    expect(dto.details, hasLength(1));
    expect(dto.details!.first.productCode, '2007786553');
  });
}
```

- [ ] **Step 5: Generate the `.g.dart` files, run tests, commit**

Run: `cd dtsretail_app && dart run build_runner build --delete-conflicting-outputs`
Run: `flutter test test/features/stock_pick/data/mappers/stock_pick_mapper_test.dart`
Expected: both tests PASS.

```bash
git add dtsretail_app/lib/features/stock_pick dtsretail_app/test/features/stock_pick
git commit -m "Add Stock Pick domain entities, DTOs, and mapper"
```

---

### Task 2: Remote datasource and repository

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/data/datasource/remote/stock_pick_remote_datasource.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/repository/stock_pick_repository.dart`
- Create: `dtsretail_app/lib/features/stock_pick/data/repository/stock_pick_repository_impl.dart`

**Interfaces:**
- Consumes: `Task 1`'s entities/DTOs/mapper.
- Produces: `StockPickRepository` with `search`, `getDetail`, `create`, `update`, `delete` — consumed by Task 3's usecases.

- [ ] **Step 1: Write the remote datasource**

```dart
// lib/features/stock_pick/data/datasource/remote/stock_pick_remote_datasource.dart
import 'package:dio/dio.dart';
import '../../../../../core/api/api_call_guard.dart';
import '../../models/stock_pick_dto.dart';

// NOTE: StockPickController returns raw Page<>/DTO JSON directly — NOT
// wrapped in the {success, data, message} ApiResponse envelope that
// StockCountController uses. Verified against
// com.dts.webapi.inventory.controller.StockPickController in dtsapi.
class StockPickRemoteDatasource {
  StockPickRemoteDatasource(this._dio);

  final Dio _dio;

  Future<StockPickSearchResponseDto> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/stock-picks/search', queryParameters: {
        'companyId': companyId,
        'branchId': branchId,
        if (status != null) 'status': status,
        if (warehouse != null) 'warehouse': warehouse,
        'page': page,
        'size': size,
      });
      return StockPickSearchResponseDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/stock-picks/$companyId/$branchId/$stockPickId');
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> create(StockPickDto dto) {
    return guardApiCall(() async {
      final response = await _dio.post('/inventory/stock-picks', data: dto.toJson());
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<StockPickDto> update(
    StockPickDto dto, {
    required String companyId,
    required String branchId,
    required String stockPickId,
  }) {
    return guardApiCall(() async {
      final response = await _dio.put('/inventory/stock-picks/$companyId/$branchId/$stockPickId', data: dto.toJson());
      return StockPickDto.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    return guardApiCall(() async {
      await _dio.delete('/inventory/stock-picks/$companyId/$branchId/$stockPickId');
    });
  }
}
```

- [ ] **Step 2: Write the repository interface and implementation**

```dart
// lib/features/stock_pick/domain/repository/stock_pick_repository.dart
import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';

abstract interface class StockPickRepository {
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page,
    int size,
  });

  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId});

  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  });

  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  });

  Future<void> delete({required String companyId, required String branchId, required String stockPickId});
}
```

```dart
// lib/features/stock_pick/data/repository/stock_pick_repository_impl.dart
import '../datasource/remote/stock_pick_remote_datasource.dart';
import '../mappers/stock_pick_mapper.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../../domain/repository/stock_pick_repository.dart';

class StockPickRepositoryImpl implements StockPickRepository {
  StockPickRepositoryImpl(this._remote);

  final StockPickRemoteDatasource _remote;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
    final dto = await _remote.search(
      companyId: companyId,
      branchId: branchId,
      status: status,
      warehouse: warehouse,
      page: page,
      size: size,
    );
    return dto.toDomain();
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) async {
    final dto = await _remote.getDetail(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    return dto.toDomain();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    final requestDto = stockPickToCreateDto(companyId: companyId, branchId: branchId, whseCode: whseCode, lines: lines);
    final resultDto = await _remote.create(requestDto);
    return resultDto.toDomain();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    final requestDto = stockPickToCreateDto(companyId: companyId, branchId: branchId, whseCode: whseCode, lines: lines);
    final resultDto = await _remote.update(requestDto, companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    return resultDto.toDomain();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    return _remote.delete(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
```

- [ ] **Step 3: Verify it compiles, commit**

Run: `cd dtsretail_app && flutter analyze lib/features/stock_pick`
Expected: no errors.

```bash
git add dtsretail_app/lib/features/stock_pick
git commit -m "Add Stock Pick remote datasource and repository"
```

---

### Task 3: Usecases and providers

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/domain/usecases/search_stock_picks_usecase.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/usecases/get_stock_pick_detail_usecase.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/usecases/create_stock_pick_usecase.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/usecases/update_stock_pick_usecase.dart`
- Create: `dtsretail_app/lib/features/stock_pick/domain/usecases/delete_stock_pick_usecase.dart`
- Create: `dtsretail_app/lib/features/stock_pick/presentation/providers/stock_pick_providers.dart`
- Test: `dtsretail_app/test/features/stock_pick/domain/usecases/search_stock_picks_usecase_test.dart`

**Interfaces:**
- Consumes: `Task 2`'s `StockPickRepository`. `core/api/dio_client.dart`'s `dioClientProvider`.
- Produces: `stockPickRepositoryProvider`, `searchStockPicksUsecaseProvider`, `getStockPickDetailUsecaseProvider`, `createStockPickUsecaseProvider`, `updateStockPickUsecaseProvider`, `deleteStockPickUsecaseProvider`, `StockPickSearchQuery(companyId, branchId, status, warehouse)`, `stockPickSearchProvider` (`FutureProvider.family<StockPickSearchResult, StockPickSearchQuery>`), `stockPickDetailProvider` (`FutureProvider.family<StockPick, ({String companyId, String branchId, String stockPickId})>`) — consumed by Tasks 7-9's pages.

- [ ] **Step 1: Write the usecases**

```dart
// lib/features/stock_pick/domain/usecases/search_stock_picks_usecase.dart
import '../entities/stock_pick.dart';
import '../repository/stock_pick_repository.dart';

class SearchStockPicksUsecase {
  SearchStockPicksUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPickSearchResult> call({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) {
    return _repository.search(companyId: companyId, branchId: branchId, status: status, warehouse: warehouse, page: page, size: size);
  }
}
```

```dart
// lib/features/stock_pick/domain/usecases/get_stock_pick_detail_usecase.dart
import '../entities/stock_pick.dart';
import '../repository/stock_pick_repository.dart';

class GetStockPickDetailUsecase {
  GetStockPickDetailUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({required String companyId, required String branchId, required String stockPickId}) {
    return _repository.getDetail(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
```

```dart
// lib/features/stock_pick/domain/usecases/create_stock_pick_usecase.dart
import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';
import '../repository/stock_pick_repository.dart';

class CreateStockPickUsecase {
  CreateStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    return _repository.create(companyId: companyId, branchId: branchId, whseCode: whseCode, lines: lines);
  }
}
```

```dart
// lib/features/stock_pick/domain/usecases/update_stock_pick_usecase.dart
import '../entities/stock_pick.dart';
import '../entities/stock_pick_line.dart';
import '../repository/stock_pick_repository.dart';

class UpdateStockPickUsecase {
  UpdateStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<StockPick> call({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    return _repository.update(companyId: companyId, branchId: branchId, stockPickId: stockPickId, whseCode: whseCode, lines: lines);
  }
}
```

```dart
// lib/features/stock_pick/domain/usecases/delete_stock_pick_usecase.dart
import '../repository/stock_pick_repository.dart';

class DeleteStockPickUsecase {
  DeleteStockPickUsecase(this._repository);

  final StockPickRepository _repository;

  Future<void> call({required String companyId, required String branchId, required String stockPickId}) {
    return _repository.delete(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
```

- [ ] **Step 2: Write the providers**

```dart
// lib/features/stock_pick/presentation/providers/stock_pick_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../data/datasource/remote/stock_pick_remote_datasource.dart';
import '../../data/repository/stock_pick_repository_impl.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/repository/stock_pick_repository.dart';
import '../../domain/usecases/create_stock_pick_usecase.dart';
import '../../domain/usecases/delete_stock_pick_usecase.dart';
import '../../domain/usecases/get_stock_pick_detail_usecase.dart';
import '../../domain/usecases/search_stock_picks_usecase.dart';
import '../../domain/usecases/update_stock_pick_usecase.dart';

final stockPickRemoteDatasourceProvider = Provider((ref) => StockPickRemoteDatasource(ref.watch(dioClientProvider)));

final stockPickRepositoryProvider = Provider<StockPickRepository>((ref) {
  return StockPickRepositoryImpl(ref.watch(stockPickRemoteDatasourceProvider));
});

final searchStockPicksUsecaseProvider = Provider((ref) => SearchStockPicksUsecase(ref.watch(stockPickRepositoryProvider)));
final getStockPickDetailUsecaseProvider = Provider((ref) => GetStockPickDetailUsecase(ref.watch(stockPickRepositoryProvider)));
final createStockPickUsecaseProvider = Provider((ref) => CreateStockPickUsecase(ref.watch(stockPickRepositoryProvider)));
final updateStockPickUsecaseProvider = Provider((ref) => UpdateStockPickUsecase(ref.watch(stockPickRepositoryProvider)));
final deleteStockPickUsecaseProvider = Provider((ref) => DeleteStockPickUsecase(ref.watch(stockPickRepositoryProvider)));

class StockPickSearchQuery {
  const StockPickSearchQuery({required this.companyId, required this.branchId, this.status, this.warehouse});
  final String companyId;
  final String branchId;
  final String? status;
  final String? warehouse;

  @override
  bool operator ==(Object other) =>
      other is StockPickSearchQuery &&
      other.companyId == companyId &&
      other.branchId == branchId &&
      other.status == status &&
      other.warehouse == warehouse;

  @override
  int get hashCode => Object.hash(companyId, branchId, status, warehouse);
}

final stockPickSearchProvider = FutureProvider.family<StockPickSearchResult, StockPickSearchQuery>((ref, query) {
  return ref.watch(searchStockPicksUsecaseProvider)(
    companyId: query.companyId,
    branchId: query.branchId,
    status: query.status,
    warehouse: query.warehouse,
  );
});

final stockPickDetailProvider = FutureProvider.family<StockPick, ({String companyId, String branchId, String stockPickId})>(
  (ref, args) {
    return ref.watch(getStockPickDetailUsecaseProvider)(
      companyId: args.companyId,
      branchId: args.branchId,
      stockPickId: args.stockPickId,
    );
  },
);
```

- [ ] **Step 3: Write the search usecase test**

```dart
// test/features/stock_pick/domain/usecases/search_stock_picks_usecase_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/domain/usecases/search_stock_picks_usecase.dart';

class _FakeStockPickRepository implements StockPickRepository {
  String? capturedStatus;
  String? capturedWarehouse;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
    capturedStatus = status;
    capturedWarehouse = warehouse;
    return const StockPickSearchResult(items: [], totalElements: 0, totalPages: 0);
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

void main() {
  test('SearchStockPicksUsecase defaults status/warehouse to null (no filter)', () async {
    final repo = _FakeStockPickRepository();
    final usecase = SearchStockPicksUsecase(repo);

    await usecase(companyId: 'BAS', branchId: 'BAS1');

    expect(repo.capturedStatus, isNull);
    expect(repo.capturedWarehouse, isNull);
  });

  test('SearchStockPicksUsecase forwards status and warehouse filters', () async {
    final repo = _FakeStockPickRepository();
    final usecase = SearchStockPicksUsecase(repo);

    await usecase(companyId: 'BAS', branchId: 'BAS1', status: 'OPEN', warehouse: 'BBPOS');

    expect(repo.capturedStatus, 'OPEN');
    expect(repo.capturedWarehouse, 'BBPOS');
  });
}
```

- [ ] **Step 4: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick`
Expected: all PASS.

```bash
git add dtsretail_app/lib/features/stock_pick dtsretail_app/test/features/stock_pick
git commit -m "Add Stock Pick usecases and Riverpod providers"
```

---

### Task 4: Promote Warehouse and WarehousePickerSheet to shared/

This is a refactor of existing, tested Stock Count code — no behavior change for Stock Count, but its imports and one call site move. Do this task carefully and run the **full** test suite at the end, not just the touched files.

**Files:**
- Create: `dtsretail_app/lib/shared/warehouse/warehouse.dart`
- Create: `dtsretail_app/lib/shared/warehouse/warehouse_dto.dart` (+ generated `.g.dart`)
- Create: `dtsretail_app/lib/shared/warehouse/warehouse_remote_datasource.dart`
- Create: `dtsretail_app/lib/shared/warehouse/warehouse_providers.dart`
- Create: `dtsretail_app/lib/shared/widgets/warehouse_selector.dart` (moved from stock_count, unchanged)
- Create: `dtsretail_app/lib/shared/widgets/warehouse_picker_sheet.dart` (moved from stock_count, generalized)
- Delete: `dtsretail_app/lib/features/stock_count/domain/entities/warehouse.dart`
- Delete: `dtsretail_app/lib/features/stock_count/data/models/warehouse_dto.dart` and `.g.dart`
- Delete: `dtsretail_app/lib/features/stock_count/data/datasource/remote/warehouse_remote_datasource.dart`
- Delete: `dtsretail_app/lib/features/stock_count/presentation/widgets/warehouse_selector.dart`
- Delete: `dtsretail_app/lib/features/stock_count/presentation/widgets/warehouse_picker_sheet.dart`
- Modify: `dtsretail_app/lib/features/stock_count/domain/repository/stock_count_repository.dart` (remove `getWarehouses`)
- Modify: `dtsretail_app/lib/features/stock_count/data/repository/stock_count_repository_impl.dart` (remove `getWarehouses` + the `WarehouseRemoteDatasource` dependency)
- Modify: `dtsretail_app/lib/features/stock_count/presentation/providers/stock_count_providers.dart` (remove warehouse provider/datasource, drop the second constructor arg)
- Modify: `dtsretail_app/lib/features/stock_count/presentation/pages/stock_count_list_page.dart` (import shared warehouse + sheet, pass `onWarehouseSelected`)
- Modify: `dtsretail_app/lib/features/stock_count/presentation/pages/stock_count_form_page.dart` (import shared `Warehouse`/`warehousesProvider`)
- Modify (test): `dtsretail_app/test/features/stock_count/presentation/stock_count_list_page_test.dart`, `stock_count_form_page_test.dart`, `pages/stock_count_detail_page_test.dart`, `domain/usecases/search_stock_counts_usecase_test.dart` — drop `getWarehouses` from each fake `StockCountRepository`, add a `warehousesProvider` override where warehouse data was previously supplied via the fake repository.
- Move + modify (test): `test/features/stock_count/presentation/widgets/warehouse_picker_sheet_test.dart` → `dtsretail_app/test/shared/widgets/warehouse_picker_sheet_test.dart`, updated for the new callback and shared import paths.

**Interfaces:**
- Produces: `Warehouse(code, description, branchCode)`, `warehousesProvider` (`FutureProvider.family<List<Warehouse>, String>`), `WarehousePickerSheet(companyId, branchId, onWarehouseSelected: void Function(String whseCode))` — consumed by Task 7 (`StockPickListPage`) and Task 9 (`StockPickFormPage`'s warehouse display), and by the now-updated `stock_count` call sites.

- [ ] **Step 1: Create the shared warehouse entity, DTO, datasource, and provider**

```dart
// lib/shared/warehouse/warehouse.dart
class Warehouse {
  const Warehouse({required this.code, required this.description, required this.branchCode});

  final String code;
  final String description;
  final String branchCode;
}
```

```dart
// lib/shared/warehouse/warehouse_dto.dart
import 'package:json_annotation/json_annotation.dart';

part 'warehouse_dto.g.dart';

// Field names verified against the dtsapi backend source
// (com.dts.webapi.dto.WarehouseDTO / WarehouseController#getWarehouses).
@JsonSerializable()
class WarehouseDto {
  WarehouseDto({required this.whse, this.description, this.branchCode});

  @JsonKey(name: 'warehouseCode')
  final String whse;

  @JsonKey(name: 'warehouseDesc')
  final String? description;

  @JsonKey(name: 'branchId')
  final String? branchCode;

  factory WarehouseDto.fromJson(Map<String, dynamic> json) => _$WarehouseDtoFromJson(json);
}

extension WarehouseDtoMapper on WarehouseDto {
  Warehouse toDomain() => Warehouse(code: whse, description: description ?? whse, branchCode: branchCode ?? '');
}
```

Note the `Warehouse` import for the extension:

```dart
// Add to the top of warehouse_dto.dart, after the json_annotation import:
import 'warehouse.dart';
```

```dart
// lib/shared/warehouse/warehouse_remote_datasource.dart
import 'package:dio/dio.dart';
import '../../core/api/api_call_guard.dart';
import 'warehouse_dto.dart';

class WarehouseRemoteDatasource {
  WarehouseRemoteDatasource(this._dio);

  final Dio _dio;

  Future<List<WarehouseDto>> getAll({required String companyId}) {
    return guardApiCall(() async {
      final response = await _dio.get('/inventory/warehouses', queryParameters: {'companyId': companyId});
      final list = response.data as List;
      return list.map((e) => WarehouseDto.fromJson(e as Map<String, dynamic>)).toList();
    });
  }
}
```

```dart
// lib/shared/warehouse/warehouse_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/dio_client.dart';
import 'warehouse.dart';
import 'warehouse_dto.dart';
import 'warehouse_remote_datasource.dart';

final warehouseRemoteDatasourceProvider = Provider((ref) => WarehouseRemoteDatasource(ref.watch(dioClientProvider)));

final warehousesProvider = FutureProvider.family<List<Warehouse>, String>((ref, companyId) async {
  final dtos = await ref.watch(warehouseRemoteDatasourceProvider).getAll(companyId: companyId);
  return dtos.map((dto) => dto.toDomain()).toList();
});
```

- [ ] **Step 2: Move `WarehouseSelector` unchanged**

Copy `lib/features/stock_count/presentation/widgets/warehouse_selector.dart` to `lib/shared/widgets/warehouse_selector.dart`, changing only its import:

```dart
// lib/shared/widgets/warehouse_selector.dart
import 'package:flutter/material.dart';
import '../warehouse/warehouse.dart';

class WarehouseSelector extends StatelessWidget {
  const WarehouseSelector({
    super.key,
    required this.warehouses,
    required this.selected,
    required this.onChanged,
  });

  final List<Warehouse> warehouses;
  final Warehouse? selected;
  final ValueChanged<Warehouse> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<Warehouse>(
      decoration: const InputDecoration(labelText: 'Warehouse'),
      initialValue: selected,
      items: warehouses
          .map((w) => DropdownMenuItem(value: w, child: Text('${w.code} · ${w.description}')))
          .toList(),
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
      validator: (value) => value == null ? 'Select a warehouse' : null,
    );
  }
}
```

Delete `lib/features/stock_count/presentation/widgets/warehouse_selector.dart`.

- [ ] **Step 3: Move and generalize `WarehousePickerSheet`**

```dart
// lib/shared/widgets/warehouse_picker_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/remembered_warehouse_storage.dart';
import '../warehouse/warehouse.dart';
import '../warehouse/warehouse_providers.dart';
import 'warehouse_selector.dart';

class WarehousePickerSheet extends ConsumerStatefulWidget {
  const WarehousePickerSheet({super.key, required this.companyId, required this.branchId, required this.onWarehouseSelected});

  final String companyId;
  final String branchId;
  final void Function(String whseCode) onWarehouseSelected;

  @override
  ConsumerState<WarehousePickerSheet> createState() => _WarehousePickerSheetState();
}

class _WarehousePickerSheetState extends ConsumerState<WarehousePickerSheet> {
  Warehouse? _selected;

  @override
  Widget build(BuildContext context) {
    final warehousesAsync = ref.watch(warehousesProvider(widget.companyId));
    final rememberedAsync = ref.watch(rememberedWarehouseStorageProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Select Warehouse', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 16),
          warehousesAsync.when(
            data: (warehouses) {
              _selected ??= _pickDefault(warehouses, rememberedAsync.asData?.value.read());
              return WarehouseSelector(
                warehouses: warehouses,
                selected: _selected,
                onChanged: (w) => setState(() => _selected = w),
              );
            },
            loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            error: (error, _) => Text('Could not load warehouses: $error'),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _selected == null ? null : _confirm,
                  child: const Text('Start Count'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Warehouse? _pickDefault(List<Warehouse> warehouses, String? rememberedCode) {
    if (warehouses.isEmpty) return null;
    if (rememberedCode != null) {
      for (final w in warehouses) {
        if (w.code == rememberedCode) return w;
      }
    }
    for (final w in warehouses) {
      if (w.branchCode == widget.branchId) return w;
    }
    return warehouses.first;
  }

  Future<void> _confirm() async {
    final selected = _selected!;
    final storage = await ref.read(rememberedWarehouseStorageProvider.future);
    await storage.save(selected.code);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    widget.onWarehouseSelected(selected.code);
  }
}
```

The only behavioral change from the original: navigation is now the caller's responsibility via `onWarehouseSelected`, instead of a hardcoded `GoRouter` push. The button label stays "Start Count" — it's meaningful for both Stock Count and Stock Pick's "start a new pick" flow, and changing it is not required for this task.

Delete `lib/features/stock_count/presentation/widgets/warehouse_picker_sheet.dart`.

- [ ] **Step 4: Update `stock_count`'s domain/data/provider layer to drop `getWarehouses`**

In `lib/features/stock_count/domain/repository/stock_count_repository.dart`, delete the import of `warehouse.dart` and the `getWarehouses` method from the interface.

In `lib/features/stock_count/data/repository/stock_count_repository_impl.dart`, remove the `WarehouseRemoteDatasource` import, the `_warehouseRemote` field, the second constructor parameter, the `warehouse.dart` import, and the `getWarehouses` override — the constructor becomes `StockCountRepositoryImpl(this._remote);` taking only the `StockCountRemoteDatasource`.

In `lib/features/stock_count/presentation/providers/stock_count_providers.dart`, delete the `warehouseRemoteDatasourceProvider` and `warehousesProvider` declarations, the `warehouse_remote_datasource.dart` and `warehouse.dart` imports, and update `stockCountRepositoryProvider` to construct with a single argument:

```dart
final stockCountRepositoryProvider = Provider<StockCountRepository>((ref) {
  return StockCountRepositoryImpl(ref.watch(stockCountRemoteDatasourceProvider));
});
```

Delete `lib/features/stock_count/domain/entities/warehouse.dart`, `lib/features/stock_count/data/models/warehouse_dto.dart`, `lib/features/stock_count/data/models/warehouse_dto.g.dart`, and `lib/features/stock_count/data/datasource/remote/warehouse_remote_datasource.dart`.

- [ ] **Step 5: Update `stock_count`'s mapper to drop the moved `WarehouseDtoMapper`**

In `lib/features/stock_count/data/mappers/stock_count_mapper.dart`, delete the `import '../models/warehouse_dto.dart';` and `import '../../domain/entities/warehouse.dart';` lines and the `WarehouseDtoMapper` extension block. Nothing else in that file changes.

- [ ] **Step 6: Update `StockCountListPage` and `StockCountFormPage` call sites**

In `lib/features/stock_count/presentation/pages/stock_count_list_page.dart`:
- Replace `import '../../domain/entities/warehouse.dart';` with `import '../../../../shared/warehouse/warehouse.dart';` and `import '../../../../shared/warehouse/warehouse_providers.dart';`.
- Replace `import '../widgets/warehouse_picker_sheet.dart';` with `import '../../../../shared/widgets/warehouse_picker_sheet.dart';`.
- Replace `ref.watch(warehousesProvider(session.companyId))` — no change needed here, `warehousesProvider` now comes from the new import.
- In `_openWarehousePicker`, add the callback:

```dart
  Future<void> _openWarehousePicker(AuthSession session) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WarehousePickerSheet(
        companyId: session.companyId,
        branchId: session.branchId,
        onWarehouseSelected: (code) => context.go('/stock-counts/new?whseCode=$code'),
      ),
    );
  }
```

(`context.go` matches the existing `_navigate` helper's use of `context.go` elsewhere in this file — GoRouter's `context` extension is already imported via `package:go_router/go_router.dart`.)

`lib/features/stock_count/presentation/pages/stock_count_form_page.dart` has no direct import of `warehouse.dart` today — it reaches `warehousesProvider(session.companyId)` only through `import '../providers/stock_count_providers.dart';`, which Step 4 just removed that symbol from. Add one import line, right after the existing `import '../providers/stock_count_providers.dart';` line:

```dart
import '../../../../shared/warehouse/warehouse_providers.dart';
```

No other change is needed in this file — the `warehousesAsync.when(data: (warehouses) => ...)` call site is unchanged, since `warehousesProvider`'s name and signature (`FutureProvider.family<List<Warehouse>, String>`) are identical to before, just relocated.

- [ ] **Step 7: Update existing Stock Count tests for the interface change**

In each of `test/features/stock_count/presentation/stock_count_list_page_test.dart`, `stock_count_form_page_test.dart`, `presentation/pages/stock_count_detail_page_test.dart`, and `domain/usecases/search_stock_counts_usecase_test.dart`: delete the `@override Future<List<Warehouse>> getWarehouses(...)` method from each `_FakeStockCountRepository`, and delete the now-unused `import 'package:dtsretail_app/features/stock_count/domain/entities/warehouse.dart';` line (replace with `import 'package:dtsretail_app/shared/warehouse/warehouse.dart';` wherever `Warehouse(...)` fixtures are still constructed).

In `stock_count_list_page_test.dart` and `stock_count_form_page_test.dart` (both of which supply warehouse fixtures for their `_warehouses`/`getWarehouses` stub), add a provider override in each `ProviderScope(overrides: [...])` list:

```dart
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
// ...
warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
```

(`stock_count_list_page_test.dart` already defines `const _warehouses = [...]` at file scope — reuse it. `stock_count_form_page_test.dart`'s `_FakeStockCountRepository.getWarehouses` returned two fixed `Warehouse` fixtures inline for every test — move that same list to a file-scope `const _warehouses` and add the override to every `ProviderScope` in that file that reaches a screen rendering the warehouse label.)

`stock_count_detail_page_test.dart`'s fake returned `const []` from `getWarehouses` and never exercises warehouse selection UI — just delete the override and the now-unused import, no provider override needed there.

`search_stock_counts_usecase_test.dart`'s fake returned `const []` and is a pure-Dart (non-widget) test — just delete the override and the now-unused import.

- [ ] **Step 8: Move and update `warehouse_picker_sheet_test.dart`**

Move `test/features/stock_count/presentation/widgets/warehouse_picker_sheet_test.dart` to `test/shared/widgets/warehouse_picker_sheet_test.dart`. Update it for the new location and callback-based API:

```dart
// test/shared/widgets/warehouse_picker_sheet_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:dtsretail_app/shared/widgets/warehouse_picker_sheet.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

Widget _buildHarness({String? selectedCode}) {
  return ProviderScope(
    overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                builder: (_) => WarehousePickerSheet(
                  companyId: 'BAS',
                  branchId: 'BAS1',
                  onWarehouseSelected: (code) => selectedCode = code,
                ),
              ),
              child: const Text('Open Sheet'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('pre-selects the branch-matching warehouse and enables Start Count', (tester) async {
    await tester.pumpWidget(_buildHarness());
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Start Count'));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('Cancel dismisses without navigating', (tester) async {
    await tester.pumpWidget(_buildHarness());
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsNothing);
  });

  testWidgets('Start Count invokes onWarehouseSelected with the selected warehouse code', (tester) async {
    String? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (_) => WarehousePickerSheet(
                      companyId: 'BAS',
                      branchId: 'BAS1',
                      onWarehouseSelected: (code) => selected = code,
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Count'));
    await tester.pumpAndSettle();

    expect(selected, 'BBPOS');
  });

  testWidgets('pre-selects a remembered warehouse over the branch default', (tester) async {
    SharedPreferences.setMockInitialValues({'remembered_warehouse_code': 'BBPOS2'});
    String? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (_) => WarehousePickerSheet(
                      companyId: 'BAS',
                      branchId: 'BAS1',
                      onWarehouseSelected: (code) => selected = code,
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Count'));
    await tester.pumpAndSettle();

    expect(selected, 'BBPOS2');
  });
}
```

Delete the old `test/features/stock_count/presentation/widgets/warehouse_picker_sheet_test.dart`.

- [ ] **Step 9: Generate `.g.dart`, run the full suite, fix any fallout, commit**

Run: `cd dtsretail_app && dart run build_runner build --delete-conflicting-outputs`
Run: `flutter analyze`
Expected: no new errors beyond the 7 pre-existing, unrelated ones (generated DTOs, `login_page.dart` unused import).
Run: `flutter test`
Expected: every test passes, including all of `stock_count`'s and the moved `warehouse_picker_sheet_test.dart`. If any test still references a deleted symbol, fix it before proceeding — this task is not done until the full suite is green.

```bash
git add dtsretail_app/lib/shared dtsretail_app/lib/features/stock_count dtsretail_app/test/shared dtsretail_app/test/features/stock_count
git commit -m "Promote Warehouse and WarehousePickerSheet to shared/ for reuse by Stock Pick"
```

---

### Task 5: `StockPickStatusChip` and `StockPickCard`

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/presentation/widgets/stock_pick_status_chip.dart`
- Create: `dtsretail_app/lib/features/stock_pick/presentation/widgets/stock_pick_card.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/widgets/stock_pick_status_chip_test.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/widgets/stock_pick_card_test.dart`

**Interfaces:**
- Consumes: `Task 1`'s `StockPick` entity.
- Produces: `stockPickStatusColor(String)`, `StockPickStatusChip(status)`, `StockPickCard(stockPick, onTap)` — consumed by Task 7 (`StockPickListPage`) and Task 8 (`StockPickDetailPage`'s status banner).

- [ ] **Step 1: Write `StockPickStatusChip`**

```dart
// lib/features/stock_pick/presentation/widgets/stock_pick_status_chip.dart
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

Color stockPickStatusColor(String status) {
  switch (status) {
    case 'OPEN':
      return AppColors.primary;
    case 'APPROVED':
      return AppColors.accent;
    case 'CLOSED':
      return AppColors.neutral;
    default:
      return AppColors.neutral;
  }
}

class StockPickStatusChip extends StatelessWidget {
  const StockPickStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = stockPickStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}
```

- [ ] **Step 2: Write `StockPickCard`**

```dart
// lib/features/stock_pick/presentation/widgets/stock_pick_card.dart
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/stock_pick.dart';
import 'stock_pick_status_chip.dart';

class StockPickCard extends StatelessWidget {
  const StockPickCard({super.key, required this.stockPick, required this.onTap});

  final StockPick stockPick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(stockPick.stockPickId, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(width: 8),
                      StockPickStatusChip(status: stockPick.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${stockPick.whseCode} · ${stockPick.totalItems} items',
                    style: const TextStyle(color: AppColors.neutral, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              stockPick.totalQty.toStringAsFixed(1),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: Write the tests**

```dart
// test/features/stock_pick/presentation/widgets/stock_pick_status_chip_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_status_chip.dart';

void main() {
  testWidgets('shows the OPEN label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'OPEN'))));
    expect(find.text('OPEN'), findsOneWidget);
  });

  testWidgets('shows the CLOSED label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StockPickStatusChip(status: 'CLOSED'))));
    expect(find.text('CLOSED'), findsOneWidget);
  });
}
```

```dart
// test/features/stock_pick/presentation/widgets/stock_pick_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_card.dart';

const _pick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 3,
  totalQty: 12,
  totalNettPrice: 359.8,
  totalNettCost: 156.9,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [],
);

void main() {
  testWidgets('renders id, status, warehouse, item count, and total qty', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: StockPickCard(stockPick: _pick, onTap: () => tapped = true))),
    );

    expect(find.text('IP0001'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('BBPOS · 3 items'), findsOneWidget);
    expect(find.text('12.0'), findsOneWidget);

    await tester.tap(find.byType(InkWell));
    expect(tapped, isTrue);
  });
}
```

- [ ] **Step 4: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick/presentation/widgets`
Expected: all PASS.

```bash
git add dtsretail_app/lib/features/stock_pick/presentation/widgets dtsretail_app/test/features/stock_pick/presentation/widgets
git commit -m "Add StockPickStatusChip and StockPickCard"
```

---

### Task 6: `StockPickLineEntry` widget

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/widgets/stock_pick_line_entry_test.dart`

**Interfaces:**
- Consumes: `Task 1`'s `StockPickLine`.
- Produces: `StockPickLineEntry(lines, onScanPressed, onSearchPressed, onQtyChanged, onRemove)` — consumed by Task 9 (`StockPickFormPage`).

- [ ] **Step 1: Write the widget**

This mirrors `lib/features/stock_count/presentation/widgets/barcode_scan_line_entry.dart` exactly, with `StockPickLine`/`qty` in place of `StockCountLine`/`countQty`:

```dart
// lib/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart
import 'package:flutter/material.dart';
import '../../domain/entities/stock_pick_line.dart';

class StockPickLineEntry extends StatelessWidget {
  const StockPickLineEntry({
    super.key,
    required this.lines,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.onQtyChanged,
    required this.onRemove,
  });

  final List<StockPickLine> lines;
  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final void Function(int index, double qty) onQtyChanged;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onScanPressed,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan barcode'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSearchPressed,
                  icon: const Icon(Icons.search),
                  label: const Text('Search product'),
                ),
              ),
            ],
          ),
        ),
        ...lines.asMap().entries.map((entry) {
          final index = entry.key;
          final line = entry.value;
          return ListTile(
            key: ValueKey('${line.productTypeCode}_${line.productCode}'),
            title: Text(line.productTitle.isEmpty ? line.productCode : line.productTitle),
            subtitle: Text(line.productCode),
            trailing: SizedBox(
              width: 140,
              child: Row(
                children: [
                  Expanded(
                    child: _QtyField(
                      qty: line.qty,
                      onChanged: (qty) => onQtyChanged(index, qty),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => onRemove(index)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Qty input for a single line. Mirrors `BarcodeScanLineEntry`'s `_QtyField`
/// — see that file for the full rationale on why the controller is
/// explicitly re-synced in `didUpdateWidget` rather than relying on
/// `TextFormField`'s `initialValue`.
class _QtyField extends StatefulWidget {
  const _QtyField({required this.qty, required this.onChanged});

  final double qty;
  final ValueChanged<double> onChanged;

  @override
  State<_QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<_QtyField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.qty.toString());
  }

  @override
  void didUpdateWidget(covariant _QtyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.qty != oldWidget.qty && !_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_focusNode.hasFocus) {
          _controller.text = widget.qty.toString();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Qty'),
      onChanged: (value) => widget.onChanged(double.tryParse(value) ?? widget.qty),
    );
  }
}
```

- [ ] **Step 2: Write the test**

```dart
// test/features/stock_pick/presentation/widgets/stock_pick_line_entry_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart';

const _line = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Test Product',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

void main() {
  testWidgets('renders scan/search buttons and existing lines', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (_, __) {},
            onRemove: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Scan barcode'), findsOneWidget);
    expect(find.text('Search product'), findsOneWidget);
    expect(find.text('Test Product'), findsOneWidget);
    expect(find.text('3.0'), findsOneWidget);
  });

  testWidgets('removing a line calls onRemove with its index', (tester) async {
    int? removedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (_, __) {},
            onRemove: (index) => removedIndex = index,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.delete_outline));
    expect(removedIndex, 0);
  });

  testWidgets('editing the qty field calls onQtyChanged with the parsed value', (tester) async {
    int? changedIndex;
    double? changedQty;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockPickLineEntry(
            lines: const [_line],
            onScanPressed: () {},
            onSearchPressed: () {},
            onQtyChanged: (index, qty) {
              changedIndex = index;
              changedQty = qty;
            },
            onRemove: (_) {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '7');
    expect(changedIndex, 0);
    expect(changedQty, 7);
  });
}
```

- [ ] **Step 3: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick/presentation/widgets/stock_pick_line_entry_test.dart`
Expected: all PASS.

```bash
git add dtsretail_app/lib/features/stock_pick/presentation/widgets/stock_pick_line_entry.dart dtsretail_app/test/features/stock_pick/presentation/widgets/stock_pick_line_entry_test.dart
git commit -m "Add StockPickLineEntry widget"
```

---

### Task 7: `StockPickListPage`

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_list_page.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/pages/stock_pick_list_page_test.dart`

**Interfaces:**
- Consumes: Task 3's `stockPickSearchProvider`/`StockPickSearchQuery`, Task 4's shared `warehousesProvider`/`WarehousePickerSheet`, Task 5's `StockPickCard`, `authStateProvider` (existing, from `features/authentication`).
- Produces: `StockPickListPage` — routed at `/stock-picks` in Task 10.

- [ ] **Step 1: Write the page**

```dart
// lib/features/stock_pick/presentation/pages/stock_pick_list_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/warehouse/warehouse.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_card.dart';

class StockPickListPage extends ConsumerStatefulWidget {
  const StockPickListPage({super.key});

  @override
  ConsumerState<StockPickListPage> createState() => _StockPickListPageState();
}

class _StockPickListPageState extends ConsumerState<StockPickListPage> {
  String? _status;
  String? _warehouse;

  static const _statusLabels = {null: 'All', 'OPEN': 'Open', 'APPROVED': 'Approved', 'CLOSED': 'Closed'};

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    final query = StockPickSearchQuery(
      companyId: session.companyId,
      branchId: session.branchId,
      status: _status,
      warehouse: _warehouse,
    );
    final resultAsync = ref.watch(stockPickSearchProvider(query));
    final warehousesAsync = ref.watch(warehousesProvider(session.companyId));

    return AppPageScaffold(
      currentPath: '/stock-picks',
      title: 'Stock Picks',
      actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _openWarehousePicker(session))],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(child: _statusDropdown()),
                const SizedBox(width: 8),
                Expanded(child: _warehouseDropdown(warehousesAsync)),
              ],
            ),
          ),
          Expanded(
            child: resultAsync.when(
              data: (result) {
                if (result.items.isEmpty) {
                  return _EmptyResults(onCreate: () => _openWarehousePicker(session));
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(stockPickSearchProvider(query).future),
                  child: ListView.builder(
                    itemCount: result.items.length,
                    itemBuilder: (context, index) {
                      final stockPick = result.items[index];
                      return StockPickCard(
                        stockPick: stockPick,
                        onTap: () =>
                            context.push('/stock-picks/${stockPick.companyId}/${stockPick.branchId}/${stockPick.stockPickId}'),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorView(
                message: error is ApiException ? error.message : 'An unexpected error occurred.',
                onRetry: () => ref.invalidate(stockPickSearchProvider(query)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusDropdown() {
    final codes = _statusLabels.keys.toList();
    return DropdownButtonFormField<String?>(
      initialValue: _status,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      items: codes
          .map((code) => DropdownMenuItem(value: code, child: Text(_statusLabels[code]!, overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: (value) => setState(() => _status = value),
    );
  }

  Widget _warehouseDropdown(AsyncValue<List<Warehouse>> warehousesAsync) {
    return warehousesAsync.when(
      data: (warehouses) => DropdownButtonFormField<String?>(
        initialValue: _warehouse,
        isExpanded: true,
        decoration: InputDecoration(
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('All Warehouses', overflow: TextOverflow.ellipsis)),
          for (final w in warehouses) DropdownMenuItem(value: w.code, child: Text(w.code, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (value) => setState(() => _warehouse = value),
      ),
      loading: () => const SizedBox(height: 48),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Future<void> _openWarehousePicker(AuthSession session) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WarehousePickerSheet(
        companyId: session.companyId,
        branchId: session.branchId,
        onWarehouseSelected: (code) => context.push('/stock-picks/new?whseCode=$code'),
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.checklist_outlined, size: 48, color: AppColors.neutral.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          const Text('No stock picks found.'),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add), label: const Text('Create Stock Pick')),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Write the test**

Mirrors `test/features/stock_count/presentation/stock_count_list_page_test.dart`'s six cases, adapted to `StockPick`/`StockPickRepository`.

```dart
// test/features/stock_pick/presentation/pages/stock_pick_list_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_list_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository({this.items = const []});

  final List<StockPick> items;
  String? lastStatus;
  String? lastWarehouse;
  int searchCallCount = 0;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
    searchCallCount++;
    lastStatus = status;
    lastWarehouse = warehouse;
    return StockPickSearchResult(items: items, totalElements: items.length, totalPages: 1);
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

const _samplePick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 10,
  totalNettPrice: 299,
  totalNettCost: 130.8,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [],
);

void main() {
  testWidgets('shows stock pick results for the authenticated session', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(_FakeStockPickRepository(items: const [_samplePick])),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IP0001'), findsOneWidget);
  });

  testWidgets('shows an empty state with a working Create Stock Pick button', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(_FakeStockPickRepository()),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No stock picks found.'), findsOneWidget);
    expect(find.text('Create Stock Pick'), findsOneWidget);

    await tester.tap(find.text('Create Stock Pick'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsOneWidget);
  });

  testWidgets('changing the status filter re-queries with the selected status', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: const [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.lastStatus, isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open').last);
    await tester.pumpAndSettle();

    expect(repo.lastStatus, 'OPEN');
  });

  testWidgets('changing the warehouse filter re-queries with the selected warehouse', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: const [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.lastWarehouse, isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String?>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('BBPOS2').last);
    await tester.pumpAndSettle();

    expect(repo.lastWarehouse, 'BBPOS2');
  });

  testWidgets('pull-to-refresh re-queries', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final repo = _FakeStockPickRepository(items: const [_samplePick]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockPickRepositoryProvider.overrideWithValue(repo),
          warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
          authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
        ],
        child: const MaterialApp(home: StockPickListPage()),
      ),
    );
    await tester.pumpAndSettle();
    final callsBeforeRefresh = repo.searchCallCount;

    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(repo.searchCallCount, greaterThan(callsBeforeRefresh));
  });
}

AuthAuthenticated _authenticatedState() {
  return AuthAuthenticated(
    AuthSession(
      loginId: 'SAM',
      firstName: 'Sam',
      lastName: 'Tan',
      fullName: 'Sam Tan',
      companyId: 'BAS',
      branchId: 'BAS1',
      roleName: 'STAFF',
      features: const ['STOCK_PICK'],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );
}

class _FakeAuthStateNotifier extends AuthStateNotifier {
  _FakeAuthStateNotifier(AuthState initial, Ref ref) : super(ref) {
    state = initial;
  }

  @override
  Future<void> restoreSession() async {}
}

class _ReadOnlyRef implements Ref {
  _ReadOnlyRef(this._container);

  final ProviderContainer _container;

  @override
  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Unexpected Ref member invoked on test stub: ${invocation.memberName}. Only read() is supported.',
    );
  }
}
```

- [ ] **Step 3: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick/presentation/pages/stock_pick_list_page_test.dart`
Expected: all 5 PASS.

```bash
git add dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_list_page.dart dtsretail_app/test/features/stock_pick/presentation/pages/stock_pick_list_page_test.dart
git commit -m "Add StockPickListPage"
```

---

### Task 8: `StockPickDetailPage`

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_detail_page.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/pages/stock_pick_detail_page_test.dart`

**Interfaces:**
- Consumes: Task 3's `stockPickDetailProvider`/`deleteStockPickUsecaseProvider`, Task 5's `stockPickStatusColor`, `shared/widgets/info_section_card.dart`'s `InfoSectionCard` (existing).
- Produces: `StockPickDetailPage(companyId, branchId, stockPickId)` — routed in Task 10. Its Edit FAB pushes to `/stock-picks/new?...` (the route Task 9 builds).

- [ ] **Step 1: Write the page**

```dart
// lib/features/stock_pick/presentation/pages/stock_pick_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/info_section_card.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_status_chip.dart';

class StockPickDetailPage extends ConsumerWidget {
  const StockPickDetailPage({super.key, required this.companyId, required this.branchId, required this.stockPickId});

  final String companyId;
  final String branchId;
  final String stockPickId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    final detailAsync = ref.watch(stockPickDetailProvider(args));

    return Scaffold(
      appBar: AppBar(
        title: Text(stockPickId),
        actions: [
          detailAsync.maybeWhen(
            data: (stockPick) => stockPick.isOpen
                ? IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmDelete(context, ref),
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: detailAsync.when(
        data: (stockPick) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusBanner(status: stockPick.status, isOpen: stockPick.isOpen),
            const SizedBox(height: 16),
            InfoSectionCard(
              title: 'Details',
              rows: [
                ('Warehouse', stockPick.whseCode),
                ('Last updated', stockPick.dateUpdated),
                ('Total Qty', stockPick.totalQty.toStringAsFixed(1)),
                ('Total Value', stockPick.totalNettPrice.toStringAsFixed(2)),
              ],
            ),
            const SizedBox(height: 20),
            Text('Lines', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final line in stockPick.lines) _LineRow(line: line),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockPickDetailProvider(args)),
        ),
      ),
      floatingActionButton: detailAsync.maybeWhen(
        data: (stockPick) => stockPick.isOpen
            ? FloatingActionButton.extended(
                onPressed: () => context.push('/stock-picks/new?companyId=$companyId&branchId=$branchId&stockPickId=$stockPickId'),
                icon: const Icon(Icons.edit),
                label: const Text('Edit'),
              )
            : null,
        orElse: () => null,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this stock pick?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(deleteStockPickUsecaseProvider)(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, required this.isOpen});

  final String status;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final color = stockPickStatusColor(status);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(isOpen ? Icons.lock_open : Icons.lock, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            'STATUS: $status',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final StockPickLine line;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 1))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.productTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(line.productCode, style: const TextStyle(color: AppColors.neutral, fontSize: 12)),
              ],
            ),
          ),
          Text('Qty: ${line.qty}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Write the test**

```dart
// test/features/stock_pick/presentation/pages/stock_pick_detail_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_detail_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';

const _line = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Existing Product',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

const _openPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_line],
);

const _closedPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP0002',
  status: 'CLOSED',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_line],
);

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository({this.detail, this.error});
  final StockPick? detail;
  final ApiException? error;
  final List<String> deletedIds = [];

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) async {
    if (error != null) throw error!;
    return detail!;
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) async {
    deletedIds.add(stockPickId);
  }
}

void main() {
  Widget buildPage(StockPickRepository repo, {String stockPickId = 'IP0001'}) {
    return ProviderScope(
      overrides: [stockPickRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: StockPickDetailPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: stockPickId),
      ),
    );
  }

  testWidgets('shows a loading indicator while fetching', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows the status, warehouse, totals, and line items once loaded', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    await tester.pumpAndSettle();

    expect(find.textContaining('OPEN'), findsWidgets);
    expect(find.text('BBPOS'), findsOneWidget);
    expect(find.text('Existing Product'), findsOneWidget);
    expect(find.text('Qty: 3.0'), findsOneWidget);
  });

  testWidgets('shows an error view on failure', (tester) async {
    await tester.pumpWidget(
      buildPage(_FakeStockPickRepository(error: const NetworkException('Unable to reach the server. Check your connection.'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unable to reach the server. Check your connection.'), findsOneWidget);
  });

  testWidgets('shows Edit and Delete for an OPEN pick', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _openPick)));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FloatingActionButton, 'Edit'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('hides Edit and Delete for a CLOSED pick', (tester) async {
    await tester.pumpWidget(buildPage(_FakeStockPickRepository(detail: _closedPick), stockPickId: 'IP0002'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FloatingActionButton, 'Edit'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('Delete asks for confirmation, then deletes and pops', (tester) async {
    final repo = _FakeStockPickRepository(detail: _openPick);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [stockPickRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const StockPickDetailPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP0001'),
                    ),
                  ),
                  child: const Text('Open Detail'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Detail'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Delete this stock pick?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, ['IP0001']);
    expect(find.text('Open Detail'), findsOneWidget);
  });

  testWidgets('Cancel on the delete confirmation does not delete', (tester) async {
    final repo = _FakeStockPickRepository(detail: _openPick);
    await tester.pumpWidget(buildPage(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, isEmpty);
  });
}
```

- [ ] **Step 3: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick/presentation/pages/stock_pick_detail_page_test.dart`
Expected: all 7 PASS.

```bash
git add dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_detail_page.dart dtsretail_app/test/features/stock_pick/presentation/pages/stock_pick_detail_page_test.dart
git commit -m "Add StockPickDetailPage with Edit and Delete"
```

---

### Task 9: `StockPickFormPage`

**Files:**
- Create: `dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart`
- Test: `dtsretail_app/test/features/stock_pick/presentation/stock_pick_form_page_test.dart`

**Interfaces:**
- Consumes: Task 3's providers, Task 4's shared `warehousesProvider`, Task 6's `StockPickLineEntry`, `core/services/barcode_scanner_service.dart`'s `barcodeScannerServiceProvider` (existing), `features/product/presentation/providers/product_providers.dart`'s `searchProductsUsecaseProvider` (existing), `features/product/presentation/pages/product_picker_page.dart`'s `ProductPickerPage` (existing).
- Produces: `StockPickFormPage(companyId, branchId, stockPickId, whseCode)` — routed in Task 10.

- [ ] **Step 1: Write the page**

```dart
// lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_line_entry.dart';

class StockPickFormPage extends ConsumerStatefulWidget {
  const StockPickFormPage({super.key, this.companyId, this.branchId, this.stockPickId, this.whseCode});

  final String? companyId;
  final String? branchId;
  final String? stockPickId;

  /// The warehouse code for a NEW pick, supplied by `WarehousePickerSheet`
  /// via the route's query parameter. Ignored when editing — an existing
  /// pick's warehouse comes from the loaded record instead.
  final String? whseCode;

  bool get isEditing => stockPickId != null;

  @override
  ConsumerState<StockPickFormPage> createState() => _StockPickFormPageState();
}

class _StockPickFormPageState extends ConsumerState<StockPickFormPage> {
  final _formKey = GlobalKey<FormState>();
  final List<StockPickLine> _lines = [];
  bool _isSaving = false;
  String? _errorMessage;

  bool _loadingExisting = false;
  bool _blockedNotOpen = false;
  String? _existingStatus;
  String? _existingWhseCode;
  String? _loadErrorMessage;

  String? get _warehouseCode => widget.isEditing ? _existingWhseCode : widget.whseCode;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _loadingExisting = true;
      Future.microtask(_loadExisting);
    }
  }

  Future<void> _loadExisting() async {
    setState(() {
      _loadingExisting = true;
      _loadErrorMessage = null;
    });
    try {
      final usecase = ref.read(getStockPickDetailUsecaseProvider);
      final existing = await usecase(
        companyId: widget.companyId!,
        branchId: widget.branchId!,
        stockPickId: widget.stockPickId!,
      );
      if (!mounted) return;

      if (!existing.isOpen) {
        setState(() {
          _blockedNotOpen = true;
          _existingStatus = existing.status;
          _loadingExisting = false;
        });
        return;
      }

      setState(() {
        _lines
          ..clear()
          ..addAll(existing.lines);
        _existingStatus = existing.status;
        _existingWhseCode = existing.whseCode;
        _loadingExisting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadErrorMessage = 'Could not load stock pick: $error';
        _loadingExisting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    if (widget.isEditing && _loadingExisting) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (widget.isEditing && _loadErrorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: AppErrorView(message: _loadErrorMessage!, onRetry: _loadExisting),
      );
    }

    if (widget.isEditing && _blockedNotOpen) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock, size: 48, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  'This pick has already been ${_existingStatus ?? 'closed'} and can no longer be edited.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!widget.isEditing && widget.whseCode == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('New Stock Pick')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.warehouse_outlined, size: 48, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  'No warehouse was selected. Please start again from Stock Picks.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go Back')),
              ],
            ),
          ),
        ),
      );
    }

    final warehousesAsync = ref.watch(warehousesProvider(session.companyId));

    return Scaffold(
      appBar: AppBar(title: Text(widget.isEditing ? 'Edit Stock Pick' : 'New Stock Pick')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            warehousesAsync.when(
              data: (warehouses) {
                final code = _warehouseCode;
                final match = warehouses.where((w) => w.code == code);
                final label = match.isNotEmpty ? '${match.first.code} · ${match.first.description}' : (code ?? '');
                return Text('Warehouse: $label', style: Theme.of(context).textTheme.titleMedium);
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text('Could not load warehouse info: $error'),
            ),
            const SizedBox(height: 16),
            StockPickLineEntry(
              lines: _lines,
              onScanPressed: () => _scanAndAddLine(session.companyId),
              onSearchPressed: () => _openProductPicker(session.companyId),
              onQtyChanged: (index, qty) => setState(() {
                final line = _lines[index];
                _lines[index] = StockPickLine(
                  productCode: line.productCode,
                  productTypeCode: line.productTypeCode,
                  productTitle: line.productTitle,
                  priceWithGst: line.priceWithGst,
                  cost: line.cost,
                  qty: qty,
                );
              }),
              onRemove: (index) => setState(() => _lines.removeAt(index)),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _isSaving ? null : () => _submit(session),
              child: _isSaving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _scanAndAddLine(String companyId) async {
    final scanner = ref.read(barcodeScannerServiceProvider);
    final barcode = await scanner.scan(context);
    if (barcode == null) return;

    try {
      final result = await ref.read(searchProductsUsecaseProvider)(
        companyId: companyId,
        searchString: barcode,
        searchKey: 3,
        size: 1,
      );
      if (result.items.isEmpty) {
        setState(() => _errorMessage = 'No product found for barcode $barcode');
        return;
      }

      _addOrMergeLine(result.items.first);
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to look up product: $error');
    }
  }

  void _openProductPicker(String companyId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductPickerPage(companyId: companyId, onProductSelected: _addOrMergeLine)),
    );
  }

  void _addOrMergeLine(Product product) {
    setState(() {
      _errorMessage = null;
      final existingIndex = _lines.indexWhere(
        (line) => line.productTypeCode == product.productTypeCode && line.productCode == product.productCode,
      );
      if (existingIndex != -1) {
        final existing = _lines[existingIndex];
        _lines[existingIndex] = StockPickLine(
          productCode: existing.productCode,
          productTypeCode: existing.productTypeCode,
          productTitle: existing.productTitle,
          priceWithGst: existing.priceWithGst,
          cost: existing.cost,
          qty: existing.qty + 1,
        );
      } else {
        _lines.add(StockPickLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          qty: 1,
        ));
      }
    });
  }

  Future<void> _submit(AuthSession session) async {
    final formValid = _formKey.currentState?.validate() ?? true;
    if (!formValid) return;

    if (_lines.isEmpty) {
      setState(() => _errorMessage = 'Add at least one line to save this pick.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (widget.isEditing) {
        final usecase = ref.read(getStockPickDetailUsecaseProvider);
        final current = await usecase(
          companyId: session.companyId,
          branchId: session.branchId,
          stockPickId: widget.stockPickId!,
        );
        if (!current.isOpen) {
          if (!mounted) return;
          setState(() {
            _blockedNotOpen = true;
            _existingStatus = current.status;
          });
          return;
        }

        await ref.read(updateStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          stockPickId: widget.stockPickId!,
          whseCode: _warehouseCode!,
          lines: _lines,
        );
      } else {
        await ref.read(createStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          whseCode: _warehouseCode!,
          lines: _lines,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
```

- [ ] **Step 2: Write the test**

Mirrors `test/features/stock_count/presentation/stock_count_form_page_test.dart`'s seven cases.

```dart
// test/features/stock_pick/presentation/stock_pick_form_page_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/services/barcode_scanner_service.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_form_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

class _FakeStockPickRepository implements StockPickRepository {
  _FakeStockPickRepository(this._byId);

  final Map<String, StockPick> _byId;
  final List<Map<String, Object?>> updateCalls = [];
  final List<Map<String, Object?>> createCalls = [];

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
    return const StockPickSearchResult(items: [], totalElements: 0, totalPages: 0);
  }

  @override
  Future<StockPick> getDetail({required String companyId, required String branchId, required String stockPickId}) async {
    final found = _byId[stockPickId];
    if (found == null) throw StateError('No fixture for $stockPickId');
    return found;
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    createCalls.add({'companyId': companyId, 'branchId': branchId, 'whseCode': whseCode, 'lines': lines});
    return StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: 'IP_NEW',
      status: 'OPEN',
      whseCode: whseCode,
      stockPickDate: '2026-07-24',
      totalItems: lines.length,
      totalQty: 0,
      totalNettPrice: 0,
      totalNettCost: 0,
      dateUpdated: '2026-07-24T00:00:00',
      lines: lines,
    );
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    updateCalls.add({'companyId': companyId, 'branchId': branchId, 'stockPickId': stockPickId, 'whseCode': whseCode, 'lines': lines});
    return StockPick(
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId,
      status: 'OPEN',
      whseCode: whseCode,
      stockPickDate: '2026-07-24',
      totalItems: lines.length,
      totalQty: 0,
      totalNettPrice: 0,
      totalNettCost: 0,
      dateUpdated: '2026-07-24T00:00:00',
      lines: lines,
    );
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    throw UnimplementedError();
  }
}

class _FakeBarcodeScannerService implements BarcodeScannerService {
  _FakeBarcodeScannerService(this.barcode);
  final String barcode;

  @override
  Future<String?> scan(BuildContext context) async => barcode;
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this._product);
  final Product _product;

  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async {
    return ProductSearchResult(items: [_product], totalElements: 1, totalPages: 1);
  }

  @override
  Future<Product> getDetail({required String companyId, required String productTypeCode, required String productCode}) async {
    return _product;
  }
}

const _scannedProduct = Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: 'P002',
  productBarcode: '1234567890',
  productTitle: 'Scanned Product',
  productBrand: 'Acme',
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 12,
  priceWithoutGst: 11,
  cost: 6,
  uom: 'EA',
  qtyOnHand: 50,
);

const _existingLine = StockPickLine(
  productCode: 'P001',
  productTypeCode: 'BOOK',
  productTitle: 'Existing Product',
  priceWithGst: 10,
  cost: 5,
  qty: 3,
);

const _openPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP001',
  status: 'OPEN',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_existingLine],
);

const _closedPick = StockPick(
  companyId: 'BAS',
  branchId: 'BAS1',
  stockPickId: 'IP002',
  status: 'CLOSED',
  whseCode: 'BBPOS',
  stockPickDate: '2026-07-24',
  totalItems: 1,
  totalQty: 3,
  totalNettPrice: 30,
  totalNettCost: 15,
  dateUpdated: '2026-07-24T10:00:00',
  lines: [_existingLine],
);

void main() {
  group('StockPickFormPage', () {
    testWidgets('create mode without a whseCode shows a defensive error and no form', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No warehouse was selected. Please start again from Stock Picks.'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('create mode with a whseCode shows the warehouse read-only and blocks submission with no lines', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('New Stock Pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Add at least one line to save this pick.'), findsOneWidget);
      expect(fakeRepo.createCalls, isEmpty);
    });

    testWidgets('edit mode loads an OPEN pick and submits an update', (tester) async {
      final fakeRepo = _FakeStockPickRepository({'IP001': _openPick});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001'),
                      ),
                    ),
                    child: const Text('Open Form'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();

      expect(find.text('Existing Product'), findsOneWidget);
      expect(find.text('Edit Stock Pick'), findsOneWidget);
      expect(find.textContaining('BBPOS · Main Warehouse'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(fakeRepo.updateCalls, hasLength(1));
      expect(fakeRepo.updateCalls.single['stockPickId'], 'IP001');
      expect(fakeRepo.updateCalls.single['whseCode'], 'BBPOS');
      expect(find.text('Open Form'), findsOneWidget);
    });

    testWidgets('edit mode blocks editing a pick that is no longer OPEN', (tester) async {
      final fakeRepo = _FakeStockPickRepository({'IP002': _closedPick});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(
            home: StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP002'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This pick has already been CLOSED and can no longer be edited.'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Scan barcode'), findsNothing);
      expect(fakeRepo.updateCalls, isEmpty);
    });

    testWidgets('scanning the same product twice merges into one line instead of duplicating it', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            barcodeScannerServiceProvider.overrideWithValue(_FakeBarcodeScannerService('1234567890')),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('1.0'), findsOneWidget);

      await tester.tap(find.text('Scan barcode'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
    });

    testWidgets('picking the same product twice via the picker merges into one line', (tester) async {
      final fakeRepo = _FakeStockPickRepository({});
      final fakeProductRepo = _FakeProductRepository(_scannedProduct);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stockPickRepositoryProvider.overrideWithValue(fakeRepo),
            productRepositoryProvider.overrideWithValue(fakeProductRepo),
            warehousesProvider('BAS').overrideWith((ref) async => _warehouses),
            authStateProvider.overrideWith((ref) => _FakeAuthStateNotifier(_authenticatedState(), _ReadOnlyRef(container))),
          ],
          child: const MaterialApp(home: StockPickFormPage(whseCode: 'BBPOS')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search product'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'anything');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Scanned Product').first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Scanned Product'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
    });
  });
}

AuthAuthenticated _authenticatedState() {
  return AuthAuthenticated(
    AuthSession(
      loginId: 'SAM',
      firstName: 'Sam',
      lastName: 'Tan',
      fullName: 'Sam Tan',
      companyId: 'BAS',
      branchId: 'BAS1',
      roleName: 'STAFF',
      features: const ['STOCK_PICK'],
      accessToken: 'a',
      refreshToken: 'r',
      accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    ),
  );
}

class _FakeAuthStateNotifier extends AuthStateNotifier {
  _FakeAuthStateNotifier(AuthState initial, Ref ref) : super(ref) {
    state = initial;
  }

  @override
  Future<void> restoreSession() async {}
}

class _ReadOnlyRef implements Ref {
  _ReadOnlyRef(this._container);

  final ProviderContainer _container;

  @override
  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Unexpected Ref member invoked on test stub: ${invocation.memberName}. Only read() is supported.',
    );
  }
}
```

- [ ] **Step 3: Run tests, commit**

Run: `cd dtsretail_app && flutter test test/features/stock_pick/presentation/stock_pick_form_page_test.dart`
Expected: all 6 PASS.

```bash
git add dtsretail_app/lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart dtsretail_app/test/features/stock_pick/presentation/stock_pick_form_page_test.dart
git commit -m "Add StockPickFormPage with scan and picker item-adding"
```

---

### Task 10: Routing, drawer, and manual verification

**Files:**
- Modify: `dtsretail_app/lib/app/router.dart`
- Modify: `dtsretail_app/lib/shared/widgets/app_drawer.dart`

**Interfaces:**
- Consumes: Tasks 7-9's pages.

- [ ] **Step 1: Add the Stock Pick routes**

In `lib/app/router.dart`, add imports:

```dart
import '../features/stock_pick/presentation/pages/stock_pick_detail_page.dart';
import '../features/stock_pick/presentation/pages/stock_pick_form_page.dart';
import '../features/stock_pick/presentation/pages/stock_pick_list_page.dart';
```

Add a new top-level route (alongside `/stock-counts`, before `/pos-shifts`):

```dart
      GoRoute(
        path: '/stock-picks',
        builder: (context, state) => const StockPickListPage(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => StockPickFormPage(
              companyId: state.uri.queryParameters['companyId'],
              branchId: state.uri.queryParameters['branchId'],
              stockPickId: state.uri.queryParameters['stockPickId'],
              whseCode: state.uri.queryParameters['whseCode'],
            ),
          ),
          GoRoute(
            path: ':companyId/:branchId/:stockPickId',
            builder: (context, state) => StockPickDetailPage(
              companyId: state.pathParameters['companyId']!,
              branchId: state.pathParameters['branchId']!,
              stockPickId: state.pathParameters['stockPickId']!,
            ),
          ),
        ],
      ),
```

- [ ] **Step 2: Enable the drawer entry**

In `lib/shared/widgets/app_drawer.dart`, replace the disabled Stock Pick `_DrawerItem`:

```dart
            _DrawerItem(
              icon: Icons.assignment_turned_in_outlined,
              label: 'Stock Pick',
              selected: currentPath.startsWith('/stock-picks'),
              onTap: () => _navigate(context, '/stock-picks'),
            ),
```

- [ ] **Step 3: Run the full suite and analyzer**

Run: `cd dtsretail_app && flutter analyze`
Expected: no new issues beyond the 7 pre-existing, unrelated ones.
Run: `flutter test`
Expected: every test passes.

- [ ] **Step 4: Manual verification**

Build and run against the live backend (mirrors the manual verification already done for Product Picker and Stock Count):
1. Open the drawer — confirm Stock Pick is enabled (no "Coming soon" badge) and POS remains enabled.
2. Tap Stock Pick — list page loads, status/warehouse filters work.
3. Tap `+` — warehouse picker sheet opens, selecting a warehouse navigates to New Stock Pick.
4. Add an item via Scan and via Search (picker) — both merge correctly.
5. Save — new pick appears in the list.
6. Tap into the new pick's detail — status banner, totals, and lines render; Edit and Delete are visible (status is OPEN).
7. Edit — form loads existing lines, warehouse is read-only, Save updates it.
8. Delete — confirmation dialog appears; confirming removes it and returns to the list.

Note any backend-side issues (e.g. auth) separately — they are outside this plan's scope, consistent with the 403/authorization work already resolved for the app.

- [ ] **Step 5: Commit**

```bash
git add dtsretail_app/lib/app/router.dart dtsretail_app/lib/shared/widgets/app_drawer.dart
git commit -m "Wire Stock Pick routes and enable the drawer entry"
```
