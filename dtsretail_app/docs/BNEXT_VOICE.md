# BNext Voice — initial implementation

## Enable and use
Settings → Voice assistant → BNext Voice. Disabled by default and stored locally per signed-in login. A three-step guide (turn it on, hold the button, what to say) opens once per login on each device, on the overview after sign-in and after the first-visit app tour; Settings → Voice assistant → How to use voice opens it again. Hold the global waveform for two seconds. Speak a single command or type it if recognition is unavailable. The waveform is derived from native sound-level callbacks, scaled for Android; iPhone reports levels on a different (dBFS) scale, so the bars are expected to stay almost flat there until that is handled; recognition and text-to-speech alternate, not concurrently. A session runs one command: the panel closes once the command is understood and does not open again until the waveform is held. It opens again by itself only when the command was not understood, up to three times. A session also ends on lifecycle interruption, logout or cancellation. The system microphone permission prompt does not end it.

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
- When the phone's best guess is not a command, its other guesses are tried.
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
- Multiple matches and weak sole matches always require selection, so an exact name still opens the picker when another candidate shares a word with it. Exact matching uses only the current company and current document, as appropriate. The app ranks the first 50 server results. The server already ranks searches of two or more words (whole phrase, then all words, then any word); single-word searches come back in product code order, so a common word can miss items beyond the first 50.
- Save, removal, price changes and persistent business actions use explicit screen confirmations. Unsupported actions are rejected. Permissions and server validation remain those of the existing UI/API; no new entitlement or backend bypass.
- English number and currency parser is deterministic; multi-action sentences and ambiguous inputs are rejected where detected. No AI, recording storage, or custom audio uploads. Native recognizers can use their own network services.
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

Remaining work: approved on-device wake-word & speaker verification model assets and enrollment; OS-specific app-intent/shortcuts launch and confirmations; compound/clarification slots; ranking of single-word searches; iPhone waveform scale; dedicated device/integration testing.
