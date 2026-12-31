import 'dart:async';
import 'dart:math' as math;

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/theme_provider.dart';

/// Words this person corrected after dictating, newest first. They stay on the
/// device and only make the recognizer prefer them.
final dictationVocabularyProvider =
    NotifierProvider<DictationVocabulary, List<String>>(
      DictationVocabulary.new,
    );

class DictationVocabulary extends Notifier<List<String>> {
  static const storageKey = 'dictation_vocabulary';
  static const _limit = 40;

  @override
  List<String> build() =>
      ref.read(savedPrefsProvider).getStringList(storageKey) ?? const [];

  /// Compares [dictated] with what the person made of it.
  void learn(String dictated, String corrected) {
    final changes = dictationCorrections(dictated, corrected);
    if (changes.isEmpty) return;
    final words = [...state];
    for (final (:from, to: replacement) in changes) {
      final to = _term(replacement);
      final heard = _term(from).isEmpty ? from : _term(from);
      // Correcting a learned word away means it was wrong here.
      words.removeWhere((word) => _same(word, heard) || _same(word, to));
      if (to.length > 2 && _soundsAlike(heard, to)) words.insert(0, to);
    }
    state = words.take(_limit).toList();
    unawaited(ref.read(savedPrefsProvider).setStringList(storageKey, state));
  }
}

/// What the recognizer should expect here, most important first: learned words,
/// then people and the channel, then unusual words from the conversation.
List<String> dictationContext({
  required List<String> learned,
  required Iterable<String> names,
  required Iterable<String> messages,
  int limit = 64,
}) {
  final found = <String, String>{};
  void add(String word) {
    if (word.length > 2) found.putIfAbsent(word.toLowerCase(), () => word);
  }

  learned.forEach(add);
  add('Buzz');
  names.expand(_words).forEach(add);
  messages.expand(_words).where(_isUnusual).forEach(add);
  return found.values.take(limit).toList();
}

/// The short replacements that turn [dictated] into [corrected]. Added or
/// removed sentences, and rewrites longer than three words, are not corrections.
List<({String from, String to})> dictationCorrections(
  String dictated,
  String corrected,
) {
  final a = _words(dictated).toList();
  final b = _words(corrected).toList();
  if (a.length * b.length > 1000000) return const [];
  final common = List.generate(
    a.length + 1,
    (_) => List.filled(b.length + 1, 0),
  );
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      common[i][j] = a[i] == b[j]
          ? common[i + 1][j + 1] + 1
          : math.max(common[i + 1][j], common[i][j + 1]);
    }
  }
  final changes = <({String from, String to})>[];
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length) {
    final (startI, startJ) = (i, j);
    while (i < a.length && j < b.length && a[i] != b[j]) {
      common[i + 1][j] >= common[i][j + 1] ? i++ : j++;
    }
    if (i == a.length || j == b.length) (i, j) = (a.length, b.length);
    final (removed, added) = (i - startI, j - startJ);
    if (removed > 0 && removed <= 3 && added > 0 && added <= 3) {
      changes.add((
        from: a.sublist(startI, i).join(' '),
        to: b.sublist(startJ, j).join(' '),
      ));
    }
    i++;
    j++;
  }
  return changes;
}

final _link = RegExp(r'\S+://\S+|\S+@\S+\.\S+');
final _word = RegExp(r"[\p{L}\p{N}]+(?:['’_][\p{L}\p{N}]+)*", unicode: true);
final _upper = RegExp(r'\p{Lu}', unicode: true);
final _lower = RegExp(r'\p{Ll}', unicode: true);
final _innerUpper = RegExp(r'[\p{L}\p{N}]\p{Lu}', unicode: true);

Iterable<String> _words(String text) =>
    _word.allMatches(text.replaceAll(_link, ' ')).map((match) => match[0]!);

bool _same(String a, String b) => a.toLowerCase() == b.toLowerCase();

/// Names and terms carry a capital, so ordinary lowercase words around them go.
/// Empty for a lowercase edit, which is rephrasing.
String _term(String phrase) {
  final words = phrase.split(' ');
  final first = words.indexWhere(_upper.hasMatch);
  if (first < 0) return '';
  return words
      .sublist(first, words.lastIndexWhere(_upper.hasMatch) + 1)
      .join(' ');
}

/// A misheard word shares its first letter or most letters with the right one.
/// Without that, the person changed their mind.
bool _soundsAlike(String from, String to) {
  final a = from.toLowerCase().replaceAll(' ', '');
  final b = to.toLowerCase().replaceAll(' ', '');
  if (a[0] == b[0]) return true;
  var row = List.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(
        math.min(
          math.min(next[j - 1], row[j]) + 1,
          row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ),
      );
    }
    row = next;
  }
  return row.last <= math.max(a.length, b.length) * 0.5;
}

/// CamelCase and acronyms. German capitalizes every noun, so one leading capital
/// says nothing.
bool _isUnusual(String word) =>
    word.length <= 24 &&
    _innerUpper.hasMatch(word) &&
    (_lower.hasMatch(word) || word.length <= 6);
