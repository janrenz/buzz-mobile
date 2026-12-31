import 'package:buzz/features/channels/message_content/speakable_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the words of a message, not its Markdown', () {
    expect(
      speakableText('''
# Stand
Das ist **fertig**, siehe [den PR](https://example.org/pull/1).

- erstens `cargo test`
- mehr unter https://example.org/a/b?c=d

---
![Bild](https://example.org/a.png)
'''),
      [
        'Stand',
        'Das ist fertig, siehe den PR.',
        'erstens cargo test',
        'mehr unter example.org',
      ],
    );
  });

  test('leaves out code blocks, closed or not', () {
    expect(speakableText('Vorher\n```dart\nfinal a = 1;\n```\nNachher'), [
      'Vorher',
      'Nachher',
    ]);
    expect(speakableText('Vorher\n```\nfinal a = 1;'), ['Vorher']);
    expect(speakableText('```\nfinal a = 1;\n```'), isEmpty);
  });
}
