import 'voice_command.dart';
import 'voice_match.dart';

/// Joins what the phone hears into one sentence.
///
/// Phones revise their guess while someone speaks, but after a short pause many
/// of them start again with only the new words. A revision replaces the current
/// words; a restart is added after them, so nothing said earlier is lost.
class VoiceTranscript {
  VoiceTranscript({DateTime Function() now = DateTime.now}) : _now = now;

  /// Long enough to be a pause in speech rather than a slow revision.
  static const pause = Duration(milliseconds: 700);

  final DateTime Function() _now;

  /// Words from recordings that have ended.
  String _finished = '';

  /// Words from before the pauses in the current recording.
  String _earlier = '';
  String _current = '';
  DateTime? _changedAt;
  bool _review = false;
  List<String> _predictions = const [];
  List<String> get predictions => _predictions;

  /// A partial hypothesis is display-only until there is a final result.
  bool get hasUnfinalized => _earlier.isNotEmpty || _current.isNotEmpty;
  bool get requiresReview => _review;

  String get text => _join(_join(_finished, _earlier), _current);

  /// Takes the phone's guesses, best first. A final result may use a later
  /// guess, but only when the best one is not a command and that one is.
  /// Set [wholeRecording] when each hypothesis covers the current recording.
  void hear(List<String> guesses, {
    required bool isFinal,
    bool wholeRecording = false,
  }) {
    final options = [for (final guess in guesses) guess.trim()]..removeWhere((guess) => guess.isEmpty);
    if (options.isNotEmpty) {
      // Some recognizers send only the final plural "s" after the full
      // partial. Recover only an already recognized stock list destination.
      final previous = text;
      if (normalizeVoice(options.first) == 's' &&
          const {'/stock-picks', '/stock-counts'}.contains(directVoiceRoute(previous))) {
        options[0] = previous;
        _finished = _earlier = _current = '';
      }
      // Android may repeat the prefix after a short pause between recordings.
      if (RegExp(r'^(?:open|show|go to)(?: stock)?$').hasMatch(normalizeVoice(_finished)) &&
          options.every((value) => directVoiceRoute(value) != null)) {
        _finished = '';
      }
      final best = options.first;
      if (!wholeRecording && _current.isNotEmpty && _startsAgain(_current, best)) {
        _earlier = _join(_earlier, _current);
      }
      // Some phones repeat the whole sentence in the last result.
      if (_earlier.isNotEmpty && _letters(best).startsWith(_letters(_earlier))) _earlier = '';
      final before = _join(_finished, _earlier);
      _current = best;
      if (isFinal) {
        final parsed = [
          for (final option in options) parseVoiceCommand(_join(before, option)),
        ];
        _predictions = [
          for (var i = 0; i < options.length; i++)
            if (parsed[i].intent != VoiceIntent.unclear) _join(before, options[i]),
        ].toSet().toList();
        // A number alone may be a product, a pick or a count: offer each.
        final choices = voiceNumberChoices(_join(before, best));
        if (choices.isNotEmpty) {
          _predictions = {
            ...choices,
            ..._predictions.where((other) => voiceNumberChoices(other).isEmpty),
          }.take(5).toList(growable: false);
          _review = true;
        } else {
          _predictions = _predictions.take(5).toList(growable: false);
        }
        var firstValid = parsed.indexWhere((command) => command.intent != VoiceIntent.unclear);
        // A generic title fallback must not hide an explicit destination.
        if (firstValid >= 0 && parsed[firstValid].intent == VoiceIntent.search &&
            !RegExp(r'^(search|find) ').hasMatch(normalizeVoice(options[firstValid]))) {
          final route = parsed.indexWhere((command) => command.intent == VoiceIntent.navigate);
          if (route >= 0) firstValid = route;
        }
        if (firstValid >= 0) {
          _current = options[firstValid];
          final selected = parsed[firstValid];
          // Do not auto-run a lower ranked guess, or two plausible commands
          // which disagree (especially quantities, prices or item names).
          if (firstValid != 0 || parsed.any((command) =>
              command.intent != VoiceIntent.unclear &&
              (command.intent, command.target, command.value, command.percent) !=
                  (selected.intent, selected.target, selected.value, selected.percent))) {
            _review = true;
          }
        }
        // A stitched partial from this recording was never explicitly final.
        if (_earlier.isNotEmpty) _review = true;
      }
      _changedAt = _now();
    }
    if (!isFinal || options.isEmpty) return;
    _finished = text;
    _earlier = '';
    _current = '';
    _changedAt = null;
  }

  bool _startsAgain(String before, String after) {
    final a = _words(before), b = _words(after);
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] == b[i]) return false;
    }
    final x = _letters(before), y = _letters(after);
    if (x.isEmpty || y.isEmpty) return false;
    // "stockpick" and "stock pick", or "at five" and "add five".
    if (voiceDistance(x, y) * 3 <= (x.length > y.length ? x.length : y.length)) return false;
    final paused = _changedAt != null && _now().difference(_changedAt!) >= pause;
    return paused || b.length < a.length;
  }

  static List<String> _words(String text) => normalizeVoice(text).split(' ');
  static String _letters(String text) => text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  static String _join(String a, String b) => a.isEmpty ? b : (b.isEmpty ? a : '$a $b');
}

/// How long to keep listening once the phone thinks someone has stopped.
/// Zero when nothing said next could change the command.
Duration voiceWaitAfter(String text) {
  final command = parseVoiceCommand(text);
  // People often pause inside a number: "twenty … five", "one two … three".
  final number = _endsWithNumber.hasMatch(normalizeVoice(text));
  if (command.intent == VoiceIntent.navigate && voiceFindRoutes.containsValue(command.target)) {
    // "Open stock pick" may be followed by the number to find.
    return const Duration(milliseconds: 1200);
  }
  return switch (command.intent) {
    VoiceIntent.search || VoiceIntent.find when number => const Duration(milliseconds: 1500),
    VoiceIntent.search => Duration.zero,
    VoiceIntent.find => const Duration(milliseconds: 800),
    VoiceIntent.unclear => const Duration(seconds: 4),
    VoiceIntent.create when command.target.isEmpty => const Duration(milliseconds: 1500),
    VoiceIntent.navigate || VoiceIntent.create || VoiceIntent.back || VoiceIntent.save || VoiceIntent.approve ||
    VoiceIntent.complete || VoiceIntent.deleteDocument || VoiceIntent.updateStock || VoiceIntent.undo ||
    VoiceIntent.cancel || VoiceIntent.help => Duration.zero,
    // A number may still be going on.
    _ when number => const Duration(milliseconds: 2500),
    // An item name may still be going on.
    _ => const Duration(milliseconds: 1500),
  };
}

final _endsWithNumber = RegExp(
    r'(?:\d|\b(?:zero|oh|one|two|three|four|five|six|seven|eight|nine|twenty|thirty|forty|fifty|sixty|'
    r'seventy|eighty|ninety|hundred|thousand|point))$');
