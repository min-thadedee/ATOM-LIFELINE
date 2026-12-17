import '../domain/models.dart';
import 'myanmar.dart';

/// Interface language for display strings.
///
/// English source text is the lookup key. Missing Myanmar entries fall back
/// to English, so an untranslated label is never blank. Stored records,
/// identifiers and protocol values are never translated.
abstract final class Strings {
  static Language language = Language.en;

  static String of(String english) =>
      language == Language.my ? (myanmar[english] ?? english) : english;

  /// Keys without a Myanmar entry, for coverage tests.
  static Iterable<String> missing(Iterable<String> keys) =>
      keys.where((k) => !myanmar.containsKey(k));
}

extension Translate on String {
  /// Translates this English source string to the current language.
  String get tr => Strings.of(this);

  /// Translates a template such as `{n} pending messages`, then fills it.
  String fill(Map<String, Object?> values) {
    var text = Strings.of(this);
    values.forEach((k, v) => text = text.replaceAll('{$k}', '${v ?? ''}'));
    return text;
  }
}

extension LanguageLabel on Language {
  /// Each language is named in its own script so it can always be found.
  String get label => switch (this) {
    Language.en => 'English',
    Language.my => 'မြန်မာ',
  };
  String get code => name;
}
