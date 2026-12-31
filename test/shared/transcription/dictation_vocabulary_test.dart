import 'package:buzz/shared/theme/theme_provider.dart';
import 'package:buzz/shared/transcription/dictation_vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [savedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
  });

  List<String> learn(String dictated, String corrected) {
    container
        .read(dictationVocabularyProvider.notifier)
        .learn(dictated, corrected);
    return container.read(dictationVocabularyProvider);
  }

  test('learns a corrected name and keeps it on the device', () {
    expect(learn('Die Bass App ist offen.', 'Die Buzz-App ist offen!'), [
      'Buzz',
    ]);
    expect(learn('Frag Krafti dazu', 'Frag @Crafti dazu'), ['Crafti', 'Buzz']);
    expect(prefs.getStringList(DictationVocabulary.storageKey), [
      'Crafti',
      'Buzz',
    ]);
  });

  test('learns a term that was heard as several words', () {
    expect(learn('Schau in Collab Hub nach', 'Schau in CollabHub nach'), [
      'CollabHub',
    ]);
  });

  test('leaves ordinary words next to a term out', () {
    expect(learn('Die Buzzet lauft jetzt', 'Die Buzz-App läuft jetzt'), [
      'Buzz App',
    ]);
  });

  test('ignores rephrasing, additions and removals', () {
    expect(learn('Wir treffen uns', 'Wir treffen uns Montag in Berlin'), []);
    expect(learn('Hallo Welt und Lisa', 'Hallo Welt'), []);
    expect(learn('das ist gut so', 'das ist prima so'), []);
    expect(learn('Komm am Montag vorbei', 'Komm am Freitag vorbei'), []);
    expect(
      learn('eins zwei drei vier Ende', 'Ganz Anders Und Neu Gesagt Ende'),
      [],
    );
  });

  test('forgets a word that is corrected away', () {
    learn('Die Bass App', 'Die Buzz App');
    expect(learn('Der Buzz ist laut', 'Der Bass ist laut'), ['Bass']);
  });

  test('context puts learned words first and only picks unusual words', () {
    expect(
      dictationContext(
        learned: ['Pansophia'],
        names: ['Lisa Maier', 'craft-apps'],
        messages: [
          'Das Haus nutzt CollabHub und die API, buzz auch: '
              'https://example.com/AbC lisa@example.com',
        ],
      ),
      [
        'Pansophia',
        'Buzz',
        'Lisa',
        'Maier',
        'craft',
        'apps',
        'CollabHub',
        'API',
      ],
    );
  });

  test('context is limited', () {
    expect(
      dictationContext(
        learned: const [],
        names: [for (var i = 0; i < 100; i++) 'Name$i'],
        messages: const [],
      ),
      hasLength(64),
    );
  });
}
