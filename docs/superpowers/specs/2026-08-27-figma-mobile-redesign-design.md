# DTS Retail Figma Mobile Redesign

## Context

The current Flutter app has the core inventory, stock count, stock pick, product, authentication, and POS-shift flows wired through Riverpod and GoRouter. Its presentation layer still uses a generic Material 3 theme, AppBar/drawer navigation, teal branding, and desktop-oriented spacing. The approved Figma direction defines a compact 390x844 mobile inventory/POS companion with indigo branding, rounded cards and controls, bottom navigation, floating actions, and light/dark variants.

## Goals

1. Align the Flutter presentation layer with the Figma mobile visual system.
2. Preserve existing API, provider, routing, validation, and business behavior.
3. Establish reusable theme tokens and mobile shell primitives so each feature stays consistent.
4. Support light and dark themes using the same component vocabulary.

## Scope

### Shared design system

- Replace the teal palette with the Figma indigo/slate palette.
- Add centralized color, spacing, radius, typography, and elevation tokens.
- Define light and dark `ThemeData` with Material 3 compatibility.
- Use the existing asset pipeline where assets already exist; use Material icons only where their glyphs match the Figma intent.
- Meet WCAG 2.1 AA contrast targets: at least 4.5:1 for normal text, 3:1 for large text and meaningful icons/UI boundaries, in both light and dark themes. Validate semantic success, warning, and error colors on every intended surface.
- Produce an icon-mapping table for every redesigned screen. Each entry records the Figma intent, Material/custom-asset resolution, source, and notes; new icon decisions must be added before use.

### Shared mobile shell

- Evolve `AppPageScaffold` into a mobile-first shell with a compact header, optional actions, bottom navigation, and optional floating action button.
- Make active navigation state route-aware through GoRouter.

#### Drawer and bottom-navigation rules

Bottom navigation covers the primary destinations represented in Figma. The definitive route assignment will be confirmed against Figma before Slice 2. Drawer navigation is reserved for secondary/utility or role-specific routes not represented in bottom navigation.

Each route belongs to exactly one navigation surface. Drawer-only routes must not be duplicated in bottom navigation, and bottom-nav destinations must not be repeated in the drawer. A compact header leading icon-button (hamburger or avatar, according to the relevant Figma screen) appears only when the current user has drawer-eligible routes. Drawer-only deep links render as normal screens with a way back to a primary destination and no persistent drawer-section chrome.

### Feature screens

Redesign the current presentation widgets/pages to match the corresponding Figma screens, starting with Login, Dashboard, Products, Stock Count, Stock Pick, POS Shifts, and Settings. Retain all existing loading, empty, error, submit, delete, scan, and refresh states.

The dashboard should use a greeting header, four KPI cards, four quick actions, recent activity, and bottom navigation. Product screens should use the pill search field, horizontal filter chips, compact product cards, and floating add action. Authentication should use the centered logo/header, pill fields, primary CTA, and biometric-style secondary actions shown in Figma.

### Dark mode

- Add a user-selectable theme mode through the app theme layer.
- Preserve semantic colors for success, warning, and error states while adapting surfaces, borders, and text for dark backgrounds.
- Avoid duplicating feature layouts for dark mode; theme tokens control the variation.

### Scope boundaries and rollout

- The Figma screens target a 390px-wide mobile viewport. Larger phones should use a centered content column with a practical maximum width; tablets and foldables are supported through usable reflow rather than a separate tablet redesign. No landscape-specific redesign is included.
- Motion is limited to lightweight, standard Flutter transitions and interaction feedback. Custom animation choreography and performance tuning beyond avoiding unnecessary rebuilds are deferred unless Figma provides explicit motion specs.
- Login Face ID and Touch ID controls are visual affordances only; real biometric authentication is out of scope.
- Ship the redesign as a route-level presentation cutover, keeping the existing domain/data behavior intact. Where practical, use a temporary local/debug presentation toggle during development so QA can compare old and new screens; no production feature flag is required unless release planning introduces one.

## Architecture

Keep the existing feature-first folder structure and Riverpod state management. Add shared presentation primitives under `lib/app/theme/` and `lib/shared/widgets/`. Feature pages remain responsible for orchestration and navigation; shared widgets remain visual and interaction-focused.

The redesign must not introduce a new state-management framework, change API contracts, or move domain/data classes unless a presentation import requires it.

## Implementation order

1. Theme tokens and light/dark Material themes.
2. Mobile shell and route-aware bottom navigation.
3. Login and dashboard.
4. Product list/detail and shared cards/chips/inputs.
5. Stock count, stock pick, POS shifts, and settings.
6. Dark-mode refinement and responsive edge cases.

## Verification

- Run the existing Flutter test suite after each major slice.
- Run `flutter analyze` and `flutter test` before completion.
- Add or update widget tests for shared shell navigation, theme-mode selection, login controls, dashboard actions, and product list interactions.
- Establish and record the pre-redesign test/coverage baseline, then ensure the redesign does not reduce it; add targeted tests for any behavior not covered by the baseline that is touched by presentation changes.
- Add golden or screenshot tests for the shared shell, login, dashboard cards, product cards, and light/dark theme variants where the Flutter test environment supports them.
- Run automated contrast checks or an equivalent color-ratio audit for text, icons, borders, and semantic states against both theme surfaces.
- Verify at 390px-wide mobile layout and ensure content remains usable on larger phones, tablets, and foldable widths.

## Non-goals

- No backend/API changes.
- No replacement of Riverpod or GoRouter.
- No new business workflows beyond the routes already present.
- No dependency on Tailwind, web-only UI libraries, or generated React code.
