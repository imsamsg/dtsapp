# Figma Mobile Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rework the existing Flutter presentation layer to match the approved Figma mobile inventory/POS design while preserving all existing behavior.

**Architecture:** Keep the feature-first Riverpod/GoRouter architecture. Add centralized theme tokens and a route-aware mobile shell under `lib/app/theme/` and `lib/shared/widgets/`, then migrate feature pages incrementally without changing domain or data contracts. Theme mode is controlled at the app layer and shared components consume semantic color tokens.

**Tech Stack:** Flutter/Dart SDK ^3.8.1, Material 3, Riverpod, GoRouter, existing Flutter widget tests and golden/screenshot tests where supported.

**Spec:** `docs/superpowers/specs/2026-08-27-figma-mobile-redesign-design.md`

## Global Constraints

- Preserve existing API, provider, routing, validation, and business behavior.
- Use WCAG 2.1 AA contrast targets: 4.5:1 normal text, 3:1 large text and meaningful icons/UI boundaries, in light and dark themes.
- Do not introduce Tailwind, web-only UI libraries, a new state-management framework, or backend changes.
- Target 390px mobile layouts; use centered constrained content on larger widths without a separate tablet redesign.
- Login Face ID and Touch ID controls are visual affordances only.
- Use lightweight standard Flutter transitions; do not add custom animation choreography.

---

### Task 1: Establish redesign baseline and icon decisions

**Files:**
- Create: `dtsretail_app/lib/app/theme/icon_mapping.md`
- Create: `dtsretail_app/test/app/theme/icon_mapping_test.dart`
- Inspect: `dtsretail_app/test/` and existing `pubspec.yaml`

**Interfaces:**
- Produces the icon-resolution table used by every feature slice.

- [ ] **Step 1: Record the current verification baseline**

Run from `dtsretail_app`:

```powershell
flutter analyze
flutter test --coverage
```

Record analyzer status, test count, and the generated `coverage/lcov.info` summary in the task notes. Do not change production code in this step.

- [ ] **Step 2: Create the icon mapping table**

Document rows for dashboard, products, scanner, more, package, search, barcode, plus, grid, list, alert, dollar, clipboard, mail, lock, eye, face, fingerprint, chevron, menu, settings, warehouse, and POS icons. Each row must include Figma intent, `Material icon` or `custom asset`, source, and visual notes.

- [ ] **Step 3: Add a table integrity test**

Test that every mapping row has a non-empty intent, resolution, source, and notes field, and that no intent is duplicated.

- [ ] **Step 4: Run the focused test**

Run `flutter test test/app/theme/icon_mapping_test.dart` and confirm it passes.

- [ ] **Step 5: Commit**

```powershell
git add lib/app/theme/icon_mapping.md test/app/theme/icon_mapping_test.dart
git commit -m "docs: define figma icon mapping baseline"
```

### Task 2: Build theme tokens and light/dark Material themes

**Files:**
- Modify: `dtsretail_app/lib/app/theme/app_theme.dart`
- Create: `dtsretail_app/lib/app/theme/app_theme_mode.dart`
- Modify: `dtsretail_app/lib/app/app.dart`
- Create: `dtsretail_app/test/app/theme/app_theme_test.dart`

**Interfaces:**
- `AppColors.primary` is `Color(0xFF4338CA)`.
- `AppColors.backgroundLight` is `Color(0xFFF8FAFC)`.
- `AppThemeMode` exposes `ThemeMode system/light/dark` selection through a Riverpod provider or app-owned state.
- `appThemeLight` and `appThemeDark` remain importable by existing callers.

- [ ] **Step 1: Write theme tests**

Cover indigo primary/background tokens, Material 3 input/button/card shapes, light/dark surface roles, and contrast ratios for primary text, secondary text, success, warning, and error states against their intended surfaces.

- [ ] **Step 2: Implement semantic tokens**

Replace teal values with Figma indigo/slate values, add surface/border/text/semantic tokens, and define spacing/radius constants. Keep compatibility aliases for callers currently using `AppColors.primary`, `warning`, `danger`, and `neutral`.

- [ ] **Step 3: Implement both themes**

Configure `ThemeData` with Geist fallback typography, rounded `InputDecorationTheme`, pill `FilledButtonTheme`, card borders, scaffold surfaces, and dark-mode equivalents. Ensure disabled states remain readable.

- [ ] **Step 4: Wire theme mode into `MaterialApp.router`**

Expose `theme`, `darkTheme`, and `themeMode` from `DtsRetailApp`; preserve the existing router instance and auth behavior.

- [ ] **Step 5: Run focused verification**

Run `flutter test test/app/theme/app_theme_test.dart` and `flutter analyze`.

- [ ] **Step 6: Commit**

```powershell
git add lib/app/theme lib/app/app.dart test/app/theme
git commit -m "feat: add figma light and dark theme tokens"
```

### Task 3: Replace the desktop shell with the mobile shell

**Files:**
- Modify: `dtsretail_app/lib/shared/widgets/app_page_scaffold.dart`
- Modify: `dtsretail_app/lib/shared/widgets/app_drawer.dart`
- Create: `dtsretail_app/lib/shared/widgets/app_bottom_navigation.dart`
- Create: `dtsretail_app/lib/shared/widgets/app_mobile_header.dart`
- Modify: `dtsretail_app/lib/app/router.dart`
- Create: `dtsretail_app/test/shared/widgets/app_page_scaffold_test.dart`

**Interfaces:**
- `AppPageScaffold({required String currentPath, required String title, required Widget body, List<Widget>? actions, Widget? floatingActionButton, String? subtitle, bool showDrawer = true})`.
- Bottom-nav destinations are `/dashboard`, `/products`, `/stock-counts`, and `/more`; secondary routes remain drawer-only.
- The shell uses `context.go()` for root destination changes and does not alter provider state.

- [ ] **Step 1: Write shell navigation tests**

Assert the active destination is highlighted, tapping each destination calls the expected route, drawer-only routes remain reachable, and the shell does not render a duplicate drawer entry for bottom-nav destinations.

- [ ] **Step 2: Implement the header and bottom navigation**

Create compact header/status spacing, route-aware bottom tabs, optional leading drawer button, and safe-area handling. Keep the existing drawer as the secondary route surface.

- [ ] **Step 3: Update route classification**

Map dashboard/products/stock-counts to bottom navigation and expose POS, settings, stock picks, and other utilities from the drawer or the More destination without duplicating primary tabs.

- [ ] **Step 4: Add constrained responsive layout**

Center the mobile content column with a practical max width on larger screens while retaining full-width 390px behavior.

- [ ] **Step 5: Run focused verification**

Run `flutter test test/shared/widgets/app_page_scaffold_test.dart` and the existing router/dashboard widget tests.

- [ ] **Step 6: Commit**

```powershell
git add lib/shared/widgets lib/app/router.dart test/shared/widgets/app_page_scaffold_test.dart
git commit -m "feat: add route-aware mobile app shell"
```

### Task 4: Redesign authentication and dashboard

**Files:**
- Modify: `dtsretail_app/lib/features/authentication/presentation/pages/login_page.dart`
- Modify: `dtsretail_app/lib/features/dashboard/presentation/pages/dashboard_page.dart`
- Modify: `dtsretail_app/lib/features/dashboard/presentation/widgets/greeting_header.dart`
- Modify: `dtsretail_app/lib/features/dashboard/presentation/widgets/quick_actions_grid.dart`
- Modify: `dtsretail_app/lib/features/dashboard/presentation/widgets/session_info_card.dart`
- Create/modify: `dtsretail_app/lib/features/dashboard/presentation/widgets/dashboard_kpi_card.dart`
- Create/modify: `dtsretail_app/lib/features/dashboard/presentation/widgets/recent_activity_list.dart`
- Modify: `dtsretail_app/test/features/authentication/presentation/login_page_test.dart`
- Modify: `dtsretail_app/test/features/dashboard/presentation/dashboard_page_test.dart`

**Interfaces:**
- Preserve `authStateProvider`, remembered username behavior, form keys, password visibility key, and submit flow.
- Preserve dashboard scan behavior and existing route targets.

- [ ] **Step 1: Extend tests for Figma structure**

Cover pill email/password fields, forgot-password affordance, sign-in loading/error states, four KPI cards, four quick actions, recent activity, and bottom navigation while retaining current authentication assertions.

- [ ] **Step 2: Implement the login screen**

Use the Figma centered logo/header, `InvenTrack` copy, pill fields, indigo CTA, divider, and visual-only Face ID/Touch ID actions. Keep validation and remembered username logic unchanged.

- [ ] **Step 3: Implement dashboard content**

Replace the session card/grid with greeting/avatar, KPI cards, quick action circles, recent activity rows, and mobile shell integration. Use session data for identity and preserve all existing action callbacks.

- [ ] **Step 4: Run focused verification**

Run the authentication and dashboard widget tests plus `flutter analyze`.

- [ ] **Step 5: Commit**

```powershell
git add lib/features/authentication lib/features/dashboard test/features/authentication test/features/dashboard
git commit -m "feat: redesign login and dashboard for mobile"
```

### Task 5: Redesign product list, detail, and shared product visuals

**Files:**
- Modify: `dtsretail_app/lib/features/product/presentation/pages/product_list_page.dart`
- Modify: `dtsretail_app/lib/features/product/presentation/pages/product_detail_page.dart`
- Modify: `dtsretail_app/lib/features/product/presentation/widgets/product_card.dart`
- Modify: `dtsretail_app/lib/features/product/presentation/widgets/product_badge.dart`
- Modify: `dtsretail_app/lib/features/product/presentation/widgets/product_image.dart`
- Create/modify: `dtsretail_app/lib/shared/widgets/app_filter_chip.dart`
- Modify: product widget/page tests under `dtsretail_app/test/features/product/`

**Interfaces:**
- Preserve product providers, initial barcode search, product detail route parameters, loading/error/empty states, and product image fallback behavior.

- [ ] **Step 1: Add widget tests for compact cards and filters**

Cover search field, horizontal filter chips, stock badges, price, chevron navigation, image fallback, and FAB visibility.

- [ ] **Step 2: Implement product list layout**

Use the Figma 390px layout: title, pill search with scanner action, horizontal chips, compact product cards, and add FAB. Keep list refresh and query behavior intact.

- [ ] **Step 3: Implement product detail layout**

Apply the same header/surface hierarchy, image treatment, semantic badges, and action affordances without changing the detail data flow.

- [ ] **Step 4: Run focused verification and commit**

Run `flutter test test/features/product` and `flutter analyze`, then commit:

```powershell
git add lib/features/product lib/shared/widgets test/features/product
git commit -m "feat: redesign product inventory screens"
```

### Task 6: Migrate stock count, stock pick, POS, settings, and remaining screens

**Files:**
- Modify presentation pages/widgets under `dtsretail_app/lib/features/stock_count/`
- Modify presentation pages/widgets under `dtsretail_app/lib/features/stock_pick/`
- Modify presentation pages/widgets under `dtsretail_app/lib/features/pos_shift/`
- Modify `dtsretail_app/lib/features/settings/presentation/pages/settings_page.dart`
- Modify shared widgets used by those features
- Update corresponding tests under `dtsretail_app/test/features/`

**Interfaces:**
- Preserve every existing provider, use case, route parameter, create/update/delete operation, scan flow, and status guard.
- Reuse the shared shell, cards, badges, filter chips, headers, and semantic theme tokens from Tasks 2–5.

- [ ] **Step 1: Update tests before each feature migration**

For each feature, add assertions for the Figma header, cards, status colors, FAB/actions, loading/error/empty states, and unchanged navigation/data callbacks.

- [ ] **Step 2: Migrate stock count and stock pick screens**

Use compact list/detail/form surfaces, warehouse selectors, status chips, line items, and Figma-style actions while preserving edit guards and submit behavior.

- [ ] **Step 3: Migrate POS shift screens**

Apply the compact list/detail cards and semantic pay/status presentation without changing shift data or detail navigation.

- [ ] **Step 4: Migrate settings and remaining routes**

Use the mobile header, grouped settings cards, drawer access, and consistent theme surfaces. Keep existing logout/theme-related behavior intact.

- [ ] **Step 5: Run feature test suites and commit**

Run the affected feature test directories and `flutter analyze`, then commit:

```powershell
git add lib/features test/features
git commit -m "feat: migrate remaining inventory workflows to mobile design"
```

### Task 7: Add visual, accessibility, and responsive verification

**Files:**
- Create/modify: golden tests under `dtsretail_app/test/goldens/`
- Create: `dtsretail_app/test/support/contrast_test_helpers.dart`
- Modify: `dtsretail_app/test/shared/widgets/app_page_scaffold_test.dart`
- Modify: `dtsretail_app/test/app/theme/app_theme_test.dart`

**Interfaces:**
- Golden fixtures cover shared shell, login, dashboard, product list, and light/dark variants.
- Contrast helper accepts foreground/background colors and returns a ratio for assertions.

- [ ] **Step 1: Add contrast helper tests**

Implement the WCAG relative-luminance formula and assert all semantic tokens meet the required ratios on their intended light/dark surfaces.

- [ ] **Step 2: Add golden/screenshot coverage**

Capture deterministic 390px-wide shell/login/dashboard/product states, including dark mode, loading, empty, and error variants where layout risk is highest.

- [ ] **Step 3: Add larger-width layout tests**

Pump widgets at 390px, 430px, 600px, and 840px widths and assert no overflow, clipped labels, or inaccessible primary actions.

- [ ] **Step 4: Run full verification**

From `dtsretail_app`:

```powershell
flutter analyze
flutter test --coverage
```

Compare the test count/coverage summary with the Task 1 baseline and update goldens only after reviewing the visual diff.

- [ ] **Step 5: Commit**

```powershell
git add test
git commit -m "test: verify mobile redesign visuals and accessibility"
```

## Plan Self-Review

- Spec coverage: theme tokens, navigation ownership, accessibility, responsive bounds, motion boundary, biometric scope, rollout/debug comparison, icon mapping, behavioral baseline, and visual verification are represented above.
- Placeholder scan: no TODO/TBD steps are required; all commands and file boundaries are explicit.
- Type consistency: `AppPageScaffold` remains the existing shared entry point; `ThemeData` and `ThemeMode` are wired through `DtsRetailApp`; feature providers and route parameters remain unchanged.
