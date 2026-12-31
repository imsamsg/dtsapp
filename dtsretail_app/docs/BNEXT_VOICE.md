# BNext Voice — recognition and prediction

## Enable and use
Settings → Voice assistant → BNext Voice. Disabled by default and stored locally per signed-in login. A three-step guide (turn it on, hold the button, what to say) opens once per login on each device, on the overview after sign-in and after the first-visit app tour; Settings → Voice assistant → How to use voice opens it again. Hold the global waveform for two seconds. Speak a single command or type it if recognition is unavailable. The waveform uses smoothed, platform-scaled native sound levels (including iOS dBFS). Recognition and text-to-speech alternate, not concurrently. Clear, final screen names and product searches open immediately. Say Open Stock Picks, Open Stock Count, a product title or a barcode. To search for a title matching a screen, say “search for” first. Other actions and uncertain results require review and Proceed. Ambiguous alternatives are presented for review; invalid commands cannot proceed. A session runs one command. A clear final navigation or search closes the panel automatically. It opens again by itself only when the command was not understood, up to three times. A session also ends on lifecycle interruption, logout or cancellation. The system microphone permission prompt does not end it.

Examples:
- Open products / open stock pick / create new stock count
- Search for basmati rice / check stock for basmati rice / check price of rice
- Add qty 5 for basmati rice / add twenty five jasmine rice
- Change basmati rice quantity to ten / reduce basmati rice by two / add five more basmati rice
- Remove basmati rice / undo / save stock pick
- Change rice price to twelve dollars fifty / set rice discount to ten percent (receive item)
- Approve this stock count (existing variance review); update stock (approved count detail); delete this stock pick (open pick detail)
- Complete receipt (existing invoice match/confirmation; save alone cannot approve/post a receipt)

Pauses, accents and mishearing:
- Phones often drop the words before a short pause and start again. The app joins the pieces. After the phone reports a pause it listens again: 1.5 seconds more when an item name or number may still be going on, 4 seconds when the sentence is not a command yet, and not at all for complete commands such as "open stock pick" or "undo". One sentence can take up to 30 seconds. Some Android phones beep each time listening restarts.
- Accent (voice panel, or Settings → Voice assistant) sets the English the phone listens for. The default is Singapore. If the phone does not support the chosen accent, its own language is used for that session.
- The recognizer receives route-specific generic command phrases via SpeechListenOptions.contextualPhrases (support varies by operating system/recognizer). The primary transcript and its alternatives are parsed locally. If guesses disagree on intent, item or value, or only a lower-ranked guess is understood, the panel highlights uncertainty and allows selection, editing, or recapture. Partial speech is never dispatched on timeout.
- Common mishearings of command words are corrected: "stock pic" → stock pick, "stock account" → stock count, "at five rice" → add five rice, "by tree" → by three. Item names are never corrected; a misheard name still needs the picker or another try.
- A page name alone, such as "stock pick", opens that page.

Not understood yet, or easily misheard:
- "Change quantity of rice to ten" (say "change rice quantity to ten").
- Adding, removing or changing an item whose name contains "and", such as "add 2 salt and pepper".
- Item names that start with a number: "add 100 Plus" is heard as 100 of "plus" (say "add 100 Plus quantity 2").
- Product Edit accepts a spoken name only when it is the full title, code or barcode of the open product; "change price to twelve dollars" needs no name.

## Scope and security
- The app's display name changes from "DTS Retail" to "BNext" on Android and iOS.
- Global navigation uses fixed existing GoRouter paths and pushes them instead of replacing unsaved forms. New pick/count uses the existing warehouse chooser. Product stock enquiries use the live stock datasource and show on-hand quantity only, in total and per warehouse; the app has no available-to-sell figure.
- Stock Pick/Count reuse existing draft-line add/merge, quantity, remove and save handlers. Stock Count approval navigates through existing variance review and stock update flow, not a separate voice API.
- Purchase Receive supports existing line quantity, invoice price/discount, remove and completion. New items invoke the existing open-order picker; users choose order/quantity because automated order allocation must not be guessed.
- Product edit supports selling price incl. GST and Save; section editors without access to the global button remain manual.
- Multiple matches and weak sole matches always require selection, so an exact name still opens the picker when another candidate shares a word with it. Exact matching uses only the current company and current document, as appropriate. The app ranks the first 50 server results; if no candidate matches, it tries up to two meaningful words as bounded fallback queries. Exact identifiers rank first, then titles and token-level spelling matches. Different explicitly spoken numeric pack sizes are excluded. Fuzzy results always require a picker. The server already ranks searches of two or more words (whole phrase, then all words, then any word); single-word searches come back in product code order, so a common word can miss items beyond the first 50.
- Save, removal, price changes and persistent business actions use explicit screen confirmations. Unsupported actions are rejected. Permissions and server validation remain those of the existing UI/API; no new entitlement or backend bypass.
- English number and currency parser is deterministic; multi-action sentences and ambiguous inputs are rejected where detected. No generative AI or separate cloud model, recording storage, or custom audio uploads. Prediction uses generic phrase hints and local deterministic command/candidate ranking. The optional TinyASR pilot below runs recognition locally. No catalog names or account data are supplied as phrase hints. Native recognizers can use their own network services.
- "Undo" reverses the latest draft change made by voice (added item, quantity, or receipt price/discount), or the latest removal whether spoken or tapped, if the line has not changed since. It goes back one step. Removed items also keep the existing Undo toast, which the voice panel can cover while it listens. This is not an accounting rollback.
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
Physical Android/iOS tests: first-use permission grant/deny, noisy environments, microphone release/background, long press/release, account switch/logout, ambiguous product selection, quantity/price/discount bounds, confirmation cancel and server error, native assistant interruptions, tablet layout and voice undo. Verify plugin/Gradle compatibility.

Remaining work: approved on-device wake-word & speaker verification model assets and enrollment; OS-specific app-intent/shortcuts launch and confirmations; compound/clarification slots; catalog-wide single-word search ranking; physical device/integration testing.

## Barcode recognition tuning

- The scan window shares the aiming frame geometry, so native scanning can constrain detection to the guide on supported platforms.
- EAN-13, EAN-8 and UPC-A are checked for exact length and GS1 check digit; UPC-E shape is checked and native decoding validates it. Internal Code128, Code39, QR and other supported labels retain their original value.
- Two consecutive detections within 900 ms are required; normal native detection runs at a 200 ms timeout. The accepted barcode stays latched while visible, including when another label is larger. After 2.5 seconds without detections of that code, it can be scanned again. Native detectors may omit empty frames, so disappearance is a heuristic, not proof of removal. Adjust quantity in the scan panel if counting multiple identical units.
- Manual entry ignores camera callbacks. Camera lifecycle, zoom and flip reset unconfirmed detections. A failed lookup does not block later scans.
- Device acceptance testing (not yet measured): test representative labels with EAN/UPC, Code128 and QR in bright, low-light and reflective conditions, at different angles/distances; include multiple labels in/out of frame, duplicate holding, re-presentation and network failure. Measure correct first-pass scan rate, false/duplicate reads, median and p95 latency. Test real Singapore/Indian/other English accents, background noise, brand names and decimal quantities/prices. Require no automatic actions beyond clear final navigation and catalog search, zero unintended persistent actions without document confirmation, and record command/quantity exact-match rates before selecting threshold changes.

## TinyASR offline recognition — Android pilot

A separate opt-in recognition engine runs TinyASR in a native Android worker;
the existing BNext command parser, permission checks, review and business flows
remain authoritative. There are no new cloud services or API changes. English
uses a single recognition language (`en`), not a locale-specific model. The
existing accent selection still applies to the system recognizer. The pilot
does not implement a wake word, speaker verification or background recording.

### Build and run

The normal `flutter run` remains unchanged. On Linux/macOS (or WSL with the
Linux Android SDK), install Flutter (lockfile requires 3.41.0 or newer), an
Android NDK r28+, Git, curl, gzip and rustup. Then, in `dtsretail_app`:

```bash
export ANDROID_NDK_HOME=/path/to/android/sdk/ndk/28.2.13676358
bash tool/prepare_tinyasr_android.sh
flutter pub get
flutter run --dart-define=BNEXT_TINYASR=true
```

Use a physical arm64 Android phone. The script builds the pinned Apache-2.0
TinyASR engine revision `c2e03f26442ab2e4b9e14c3919a85eede2f86d84`,
checks exact publisher SHA-256 hashes of the English-capable model
(`en-es-it-pt.tzf.gz`) and Silero VAD, checks the model license, and packages
the uncompressed assets and native library. License notices are packaged too.
Model payloads are generated, not committed. The compressed downloads total
approximately 34 MB; installed size and RAM consumption are device dependent.
No model downloads occur while the app is running.

Sources: [engine](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84)
and [model publisher](https://huggingface.co/TelegramMessenger/TinyASR).
Review the exact model and third-party licenses again before public or
commercial distribution.

Without the define, on unsupported platforms (including iOS), for non-English
recognition, or when the pilot cannot start safely before capture, BNext uses
the existing platform speech service. First-use microphone permission is
requested by the existing platform service; subsequent captures may use
TinyASR. A failure after capture starts requires a retry; it cannot start a
second microphone automatically. Platform fallback may use a network service.

### Verification and acceptance

Run the voice tests and Android pilot debug build:
```bash
flutter test test/core/voice test/shared/widgets/voice
flutter build apk --debug --target-platform android-arm64 --dart-define=BNEXT_TINYASR=true
unzip -l build/app/outputs/flutter-apk/app-debug.apk | grep -E 'lib/arm64-v8a/libtinyasr_bnext.so|assets/tinyasr/(model.tzf|silero_vad.onnx)'
```
Verify that all three APK entries exist. These checks are not a physical-device
microphone test. The optional CI template is `tool/bnext-tinyasr-workflow.yml`;
a repository maintainer can copy it to `.github/workflows/bnext-tinyasr.yml`
to enable that automated build and test workflow.

On an arm64 device test normal mode and pilot mode (use the same phrase set and noise conditions for both engines):

| Case | Expected |
| --- | --- |
| Open Stock Picks / Open Stock Count | Correct distinct route; direct final navigation |
| Bare barcode (including leading zero) or product title | Product search; no inventory mutation |
| Ambiguous command, partial result, interrupted microphone | Review or retry; no automatic mutation |
| Add quantity / change price / approve or save | Existing review and document confirmations stay enforced |
| First-use permission, denied permission, missing assets, no native ABI | Existing safe fallback or unavailable message |
| Cancel, rapid restart, background, logout, TTS | Microphone released, no stale result or concurrent capture |
| Airplane mode with valid assets and permission | On-device transcription; product network search still requires connectivity |

Measure cold and warm microphone start, first partial, silence-to-final,
navigation dispatch latency, and exact command/code recognition on real
Singapore and other English accents. Aim for warm microphone readiness
and first partial within 500 ms where hardware allows, silence-to-final
within roughly 600 ms, and navigation shortly after final. These are pilot
targets, **not measured app performance**. Do not enable the flag by default
until device acceptance passes. To roll back, omit the define and remove
`android/app/src/main/assets/tinyasr/` and the generated
`android/app/src/main/jniLibs/arm64-v8a/libtinyasr_bnext.so` before rebuilding.
