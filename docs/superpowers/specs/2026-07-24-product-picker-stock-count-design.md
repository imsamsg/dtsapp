# dtsretail-app: Product Picker for Stock Count (Part 1)

## Context

`StockCountFormPage`'s only way to add a line today is `BarcodeScanLineEntry`'s single "Scan barcode to add line" button — an exact-match barcode search (`searchKey: 3`, first result taken) via the existing `searchProductsUsecaseProvider`. There is no way to browse or search by title/code, and no suggestions.

This is Part 1 of a two-part effort. Part 1 builds a reusable `ProductPickerPage` and wires it into Stock Count. Part 2 (separate, future spec) builds the new Stock Pick feature (search + create, with item-adding) reusing this same picker — confirmed buildable against a full, already-existing backend CRUD API (`StockPickController`: search/get/create/update/delete/approve). Part 2 is out of scope here.

## Scope (Part 1)

1. A new, reusable `ProductPickerPage` — full-screen product search with lean result cards, live-added via tap, staying open across multiple picks.
2. Wiring it into `StockCountFormPage` alongside (not replacing) the existing scan button.
3. Extracting the scan handler's product-merge logic into a shared method so both scan and picker-tap drive identical add/merge behavior.

**Explicitly out of scope:**
- Stock Pick itself (Part 2, separate spec).
- Recent-search chips on the picker (Product Catalog has these for browsing; this picker is a focused add-and-continue task). Easy to add later by reusing the existing `RecentSearchesStorage` if wanted.
- A configuration object for hypothetical future pickers (Supplier/Customer/Warehouse pickers, Purchase/Sales consumers) — none of these exist or were requested. The picker is built for its two known real consumers (Stock Count now, Stock Pick next), both needing identical behavior.
- Filtering out discontinued products — no existing search flow in this app does this, and a discontinued product can still have physical stock a count legitimately needs to include.
- Deep-linking or state-restoration support for the picker or the form it's opened from — neither exists anywhere in this app today for any in-progress form.

## Architecture

New files under the existing `product` feature module (a product-search concern, not stock-count-specific):
- `lib/features/product/presentation/pages/product_picker_page.dart`
- `lib/features/product/presentation/widgets/product_picker_card.dart`

`ProductPickerPage` takes `onProductSelected: void Function(Product)` as an **ordinary constructor parameter**, not data passed through GoRouter's `extra`. It is pushed via `Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductPickerPage(onProductSelected: ...)))` rather than being registered as a named route in `router.dart`. This mirrors an existing precedent already in this app: `WarehousePickerSheet` (Stock Count's warehouse picker) is shown via `showModalBottomSheet` with plain constructor parameters (`companyId`, `branchId`), not a GoRouter route — because it's a picker *within* a workflow, not a primary, URL-addressable destination. `ProductPickerPage` follows the same reasoning: it's a full-screen picker, but still a sub-screen of whatever flow opens it, not somewhere a user navigates to directly.

The picker calls `onProductSelected(product)` on every tap and **stays open** — it does not pop after a selection, and does not know or care what "adding a line" means for its caller. This keeps it fully reusable for Part 2 (Stock Pick) without any changes: `StockPickFormPage` will pass its own `onProductSelected` callback the same way.

Because each tap invokes the callback immediately (not on return), the caller's state is updated in real time while the picker is open — no synchronization step is needed when the user navigates back.

`ProductPickerPage` reuses the existing `searchProductsUsecaseProvider` (same repository, usecase, and pagination the Product Catalog search already uses) — no new search infrastructure.

## Picker page

**Search**: a debounced (400ms) text field plus the existing search-key dropdown (Any / Code / Barcode / Title), identical to Product Catalog's. Results load via the same server-paginated infinite-scroll pattern (scrolling near the bottom loads the next page).

**Results**: a single-column list of `ProductPickerCard` rows (not a 2-column grid like Product Catalog) — the lean card carries less visual weight than the full `ProductCard`, and a single-column list reads faster for a rapid pick-many-items task, closer in spirit to `StockCountCard`'s list than the catalog's grid. Each card shows: thumbnail image, title, product code, barcode, and current qty-on-hand — no price, no category/stock-status badges (not relevant while picking items for a count).

**Tap behavior**: tapping anywhere on a card calls `onProductSelected(product)` and:
- Shows a brief `SnackBar` ("Added: {title}").
- Increments a small running counter shown in the app bar (e.g. "3 added"), since the user can't see the form's actual line list while the picker is open and needs confidence the session is accumulating correctly.
- The page does not pop. The user taps back (standard app-bar back button) when done.

**States**: loading spinner, `AppErrorView` with retry on failure, "No products found" empty state — all identical in shape to Product Catalog's existing states, just reused, not reimplemented.

## Stock Count form integration

`BarcodeScanLineEntry`'s single scan button becomes a row of two equal-width buttons: **Scan** (existing, unchanged) and **Search** (new — opens the picker).

The existing scan handler's product-resolve-then-merge logic is split: the merge step (dedup by `productTypeCode`+`productCode`, increment `countQty` by 1 on a repeat; otherwise append a new line at qty 1) becomes its own method, `_addOrMergeProduct(Product product)`, on `_StockCountFormPageState`. The scan handler calls it after resolving a barcode to a product; the picker's `onProductSelected` callback *is* this method directly — both paths drive the exact same, already-correct merge behavior, with no duplicated logic.

## Testing

- `ProductPickerPage`: search-key filtering re-queries correctly, debounce behavior, infinite scroll loads more results, tapping a card invokes `onProductSelected` with the correct product and the page does not pop, the running counter increments per tap, loading/error/empty states render correctly.
- `ProductPickerCard`: renders image, title, code, barcode, and qty-on-hand from a `Product` fixture.
- `StockCountFormPage` (updated): the new Search button opens `ProductPickerPage`; `_addOrMergeProduct` is exercised identically via a simulated barcode scan and via a simulated picker callback (same merge assertions on both paths); existing scan-only tests continue passing unchanged.

## Non-goals

No backend changes (all data comes from the existing, already-wired `searchProductsUsecaseProvider`). No Stock Pick (Part 2, separate spec). No recent-search chips, no picker configuration object, no discontinued-product filtering, no deep-linking/state-restoration support — all covered under Explicitly out of scope above.
