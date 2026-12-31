import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/theme_provider.dart';

/// The language to dictate in, or null to go by the device's languages. The
/// choice stays on the device.
final dictationLanguageProvider =
    NotifierProvider<DictationLanguageChoice, DictationLanguage?>(
      DictationLanguageChoice.new,
    );

/// Languages the bundled recognizer knows, under their own names.
enum DictationLanguage {
  de('Deutsch'),
  en('English'),
  es('Español'),
  fr('Français'),
  it('Italiano'),
  pt('Português');

  const DictationLanguage(this.label);

  final String label;
}

class DictationLanguageChoice extends Notifier<DictationLanguage?> {
  static const storageKey = 'dictation_language';

  @override
  DictationLanguage? build() => DictationLanguage.values
      .asNameMap()[ref.read(savedPrefsProvider).getString(storageKey)];

  void choose(DictationLanguage? language) {
    state = language;
    final prefs = ref.read(savedPrefsProvider);
    unawaited(
      language == null
          ? prefs.remove(storageKey)
          : prefs.setString(storageKey, language.name),
    );
  }
}
