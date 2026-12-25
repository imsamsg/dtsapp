# dtsretail-app: Stock Pick

## Context

Stock Pick is a new feature — nothing exists for it in the mobile app today (no pages, no routes; the drawer entry is a hardcoded "Coming soon" placeholder). The backend is fully ready: `StockPickController` (`/api/v1/inventory/stock-picks`) supports search, get-by-id (with details embedded), create, update, delete, approve, get-by-terminal, and delete-terminal-item.

This is the deferred "Part 2" from the Product Picker work: reuse the same `ProductPickerPage` built for Stock Count's item-adding flow, applied to a new Stock Pick search-and-create feature. Stock Pick's structure closely mirrors the existing Stock Count feature (list page, detail page, form page, warehouse picker), so this spec leans on that precedent throughout rather than re-deriving each decision from scratch.

## Scope

1. `StockPickListPage` — search/filter and browse existing stock picks.
2. `StockPickDetailPage` — view a pick's header info and line items, with Edit and Delete actions.
3. `StockPickFormPage` — create a new pick or edit an existing OPEN one, adding items via barcode scan or the search picker (reusing `ProductPickerPage`).
4. Promote `Warehouse` (entity, datasource, `warehousesProvider`) and `WarehousePickerSheet` out of the `stock_count` feature into `shared/`, since Stock Pick is a second real consumer needing identical warehouse-selection behavior.
5. Enable the Stock Pick drawer entry.

**Explicitly out of scope:**
- Approve action (backend has `POST .../approve`, but this wasn't asked for; mirrors the "no approve in v1" call already made for Stock Count).
- POS-terminal-linked stock picks (`getStockPickByTerminal`, `deleteTerminalStockPickItem`) — these serve a separate in-store POS cashier workflow, not the search-and-create flow requested here.
- Import-selection / `updateStockPickImportStatus` and `deleteOldStockPicks` — backend-internal batch operations, not user-facing.
- Any backend changes — all data comes from the existing, already-wired `StockPickController`.

## Architecture

### Data layer

New `stock_pick` feature module, structured identically to `stock_count`:

- `domain/entities/stock_pick.dart` — `StockPick` (companyId, branchId, stockPickId, status, whseCode, stockPickDate, totalItems, totalQty, totalNettPrice, totalNettCost, dateUpdated, createdBy, lines), with an `isOpen` getter (`status == 'OPEN'`) mirroring `StockCount.isOpen`.
- `domain/entities/stock_pick_line.dart` — `StockPickLine` (productTypeCode, productCode, productTitle, qty, priceWithGst, cost), mirroring `StockCountLine`'s shape with `qty` in place of `countQty`.
- `data/models/stock_pick_dto.dart` (+ `.g.dart`) and `stock_pick_line_dto.dart` (+ `.g.dart`) — map only the fields the mobile UI uses. The backend's `StockPickDetailDto` carries many fields (`stkCntId`, `prodMatrixCode`, `binLocId`, `subjectCode`, `importSelYN`/`importSelBy`, `pickedBy`/`datePicked`) that belong to backend import/POS-integration processes this app doesn't touch — these are omitted, same reasoning as Stock Count's DTO trimming.
- `data/datasource/remote/stock_pick_remote_datasource.dart` — search, getById (details come embedded), create (POST), update (PUT), delete (DELETE), calling `/api/v1/inventory/stock-picks/**`.
- `data/mappers/stock_pick_mapper.dart` — DTO ⇄ entity, DTO → request body for create/update. `type` is hardcoded to `"PDA"` on create (not user-facing), mirroring Stock Count's hardcoded `cntType: 'CNT'`.
- `data/repository/stock_pick_repository_impl.dart` + `domain/repository/stock_pick_repository.dart`.
- `domain/usecases/`: `search_stock_picks_usecase.dart`, `get_stock_pick_detail_usecase.dart`, `create_stock_pick_usecase.dart`, `update_stock_pick_usecase.dart`, `delete_stock_pick_usecase.dart`.
- `presentation/providers/stock_pick_providers.dart` — mirrors `stock_count_providers.dart`: datasource/repository/usecase providers, `StockPickSearchQuery` (companyId, branchId, status, warehouse), `stockPickSearchProvider` (`FutureProvider.family`), `stockPickDetailProvider` (`FutureProvider.family`).

### Shared warehouse promotion

Move from `features/stock_count/{domain/entities/warehouse.dart, data/.../warehouse_remote_datasource.dart}` and the `warehousesProvider` (currently in `stock_count_providers.dart`) into `shared/warehouse/` (entity, datasource, and a standalone `warehousesProvider`). `StockCountRepositoryImpl` and its callers update their imports; no behavior changes for Stock Count.

`WarehousePickerSheet` and `WarehouseSelector` move to `shared/widgets/`. `WarehousePickerSheet`'s hardcoded `_startCount()` navigation (`router.push('/stock-counts/new?whseCode=...')`) becomes a constructor callback: `onWarehouseSelected: void Function(String whseCode)`. `StockCountListPage` passes `onWarehouseSelected: (code) => context.push('/stock-counts/new?whseCode=$code')`; `StockPickListPage` passes the equivalent `/stock-picks/new?whseCode=$code`. This is the same constructor-callback pattern already used for `ProductPickerPage`.

### Screens

**`StockPickListPage`** (`/stock-picks`) — mirrors `StockCountListPage` exactly: a status dropdown (All / Open / Approved / Closed) and warehouse dropdown filter row, `stockPickSearchProvider`-backed list of `StockPickCard` (pull-to-refresh, empty state with a "Create Stock Pick" button), `+` app-bar action opens the shared `WarehousePickerSheet`.

**`StockPickCard`** — mirrors `StockCountCard`: stockPickId + `StockPickStatusChip`, `whseCode · totalItems items` subtitle, trailing `totalQty`.

**`StockPickStatusChip`** / `stockPickStatusColor` — mirrors `StockCountStatusChip`/`stockCountStatusColor` for OPEN/APPROVED/CLOSED.

**`StockPickDetailPage`** (`/stock-picks/:companyId/:branchId/:stockPickId`) — mirrors `StockCountDetailPage`: status banner, `InfoSectionCard` (Warehouse, Last updated, Total Qty, Total Value — `totalNettPrice`, the pick's net sell value), line rows (title, code, qty). Two actions, both gated on `isOpen` (same defensive reasoning as Stock Count's edit guard — the backend enforces no status check on update or delete, so the client is the only thing preventing a non-OPEN pick from being silently mutated or removed):
- **Edit** FAB → pushes `/stock-picks/new?companyId=...&branchId=...&stockPickId=...`.
- **Delete** app-bar icon → confirmation dialog ("Delete this stock pick? This cannot be undone.") → `deleteStockPickUsecase` → pop back to the list and refresh.

**`StockPickFormPage`** (`/stock-picks/new`, create or edit via optional `stockPickId`/`whseCode` query params) — mirrors `StockCountFormPage` structurally: same "no warehouse selected" and "not OPEN, can't edit" guard screens, same load-existing-on-edit flow re-checked immediately before submit. Warehouse is shown read-only. Items are added via a new `StockPickLineEntry` widget (own file, mirroring `BarcodeScanLineEntry` but typed to `StockPickLine`/`qty` instead of `StockCountLine`/`countQty` — kept as a separate widget rather than generalizing `BarcodeScanLineEntry`, consistent with `ProductPickerCard` being separate from `ProductCard`): a scan button (`barcodeScannerServiceProvider`, exact-barcode search, `searchKey: 3`) and a search button opening `ProductPickerPage(companyId: ..., onProductSelected: _addOrMergeLine)`. Both paths call the same `_addOrMergeLine(Product product)` method (dedup by `productTypeCode` + `productCode`, increment `qty` by 1 on repeat), exactly as Stock Count's `_addOrMergeProduct` does.

### Routing and navigation

```
GoRoute(path: '/stock-picks', builder: StockPickListPage, routes: [
  GoRoute(path: 'new', builder: StockPickFormPage),      // ?whseCode=, or ?companyId=&branchId=&stockPickId= for edit
  GoRoute(path: ':companyId/:branchId/:stockPickId', builder: StockPickDetailPage),
])
```

`app_drawer.dart`'s Stock Pick entry drops `enabled: false`, gets `selected: currentPath.startsWith('/stock-picks')` and `onTap: () => _navigate(context, '/stock-picks')` — same shape as the POS entry.

## Testing

Mirrors Stock Count's existing test coverage shape: mapper tests (DTO ⇄ entity), usecase tests, widget tests for `StockPickListPage` (status/warehouse filtering, empty state, pull-to-refresh), `StockPickDetailPage` (status banner, Edit/Delete visibility gated on status, delete confirmation flow), `StockPickFormPage` (create, edit-blocked-when-not-OPEN, scan and picker paths both merging into `_addOrMergeLine` identically, same-product-twice merge), `StockPickCard`, `StockPickStatusChip`, `StockPickLineEntry`. The generalized `WarehousePickerSheet` test file is updated for the new `onWarehouseSelected` callback signature; a new equivalent test (or an added case) confirms it drives the Stock Pick warehouse-then-create flow the same way it already does for Stock Count.

## Non-goals

No backend changes. No approve action, no POS-terminal-linked picks, no import-selection flows — all covered under Explicitly out of scope above. No deep-linking/state-restoration support (consistent with the rest of this app).
