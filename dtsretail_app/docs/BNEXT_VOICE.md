# BNext Voice — initial implementation

## Enable and use
Settings → Voice assistant → BNext Voice. Disabled by default and stored locally per signed-in login. Hold the global waveform for three seconds. Speak a single command or type it if recognition is unavailable. The waveform is derived from native sound-level callbacks; recognition and text-to-speech alternate, not concurrently. A foreground session ends on lifecycle interruption, logout, cancellation, three unclear results, or after one command if conversation mode is disabled.

Examples:
- Open products / open stock pick / create new stock count
- Search for basmati rice / check stock for basmati rice / check price of rice
- Add qty 5 for basmati rice / add twenty five jasmine rice
- Change basmati rice quantity to ten / reduce basmati rice by two / add five more basmati rice
- Remove basmati rice / undo / save stock pick
- Change rice price to twelve dollars fifty / set rice discount to ten percent (receive item)
- Approve this stock count (existing variance review); update stock (approved count detail); delete this stock pick (open pick detail)
- Complete receipt (existing invoice match/confirmation; save alone cannot approve/post a receipt)

## Scope and security
- Global navigation uses fixed existing GoRouter paths and pushes them instead of replacing unsaved forms. New pick/count uses the existing warehouse chooser. Product stock enquiries use the live stock datasource and distinguish on-hand from available-to-sell.
- Stock Pick/Count reuse existing draft-line add/merge, quantity, remove and save handlers. Stock Count approval navigates through existing variance review and stock update flow, not a separate voice API.
- Purchase Receive supports existing line quantity, invoice price/discount, remove and completion. New items invoke the existing open-order picker; users choose order/quantity because automated order allocation must not be guessed.
- Product edit supports selling price incl. GST and Save; section editors without access to the global button remain manual.
- Multiple matches and weak sole matches always require selection. Exact matching uses only the current company and current document, as appropriate. Results are ranked within the first 50 server results; a backend relevance index would improve full-catalog recall.
- Save, removal, price changes and persistent business actions use explicit screen confirmations. Unsupported actions are rejected. Permissions and server validation remain those of the existing UI/API; no new entitlement or backend bypass.
- English number and currency parser is deterministic; multi-action sentences and ambiguous inputs are rejected where detected. No AI, recording storage, or custom audio uploads. Native recognizers can use their own network services.
- User may undo a draft quantity change if the line still exists with the changed value. Removed items use the existing Undo toast. This is not an accounting rollback.
- No custom background microphone, wake-word detector, or speaker verification is shipped. Toggles are deliberately disabled until actual models, license and accuracy are validated. Never use speaker matching as proof of authorization. OS assistants can open the app under its display name BNext; an OS-controlled confirmation before launch cannot be guaranteed. In-app code never invokes Siri/Google Assistant/Gemini.
- No backend changes, no new permission bypass; existing app's server-side concurrency/authorization limitations are unchanged.

## Verify before merge
From dtsretail_app with a supported Flutter SDK:
```
flutter pub get
dart format lib/core/voice lib/shared/widgets/voice test/core/voice
flutter analyze
flutter test
flutter build apk --debug
# on macOS: flutter build ios --no-codesign
```
Commit the generated pubspec.lock. Physical Android/iOS tests: permission grant/deny, noisy environments, microphone release/background, long press/release, account switch/logout, ambiguous product selection, quantity/price/discount bounds, confirmation cancel and server error, native assistant interruptions, tablet layout and voice undo. Verify plugin/Gradle compatibility.

Remaining work: approved on-device wake-word & speaker verification model assets and enrollment; OS-specific app-intent/shortcuts launch and confirmations; compound/clarification slots; global relevance indexing; dedicated device/integration testing.
