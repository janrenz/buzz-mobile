part of '../channel_detail_page_test.dart';

/// Draws a card under messages that start with "card:".
final class _CardExtension extends BuzzExtension {
  @override
  String get id => 'test.cards';

  @override
  List<ExtensionDestination> destinations(ExtensionHost host) => const [];

  @override
  Widget? messageCard(ExtensionHost host, ExtensionMessage message) =>
      message.content.startsWith('card:')
      ? Text('${message.channelId}/${message.id}/${message.rootId}')
      : null;
}

final class _FaultyExtension extends BuzzExtension {
  @override
  String get id => 'test.faulty';

  @override
  List<ExtensionDestination> destinations(ExtensionHost host) => const [];

  @override
  Widget? messageCard(ExtensionHost host, ExtensionMessage message) =>
      throw StateError('faulty');
}

void messageCardTests() {
  final events = [
    _textMsg(id: threadIdRoot, pubkey: 'alice', content: 'card: root'),
    _textMsg(
      id: threadIdR1,
      pubkey: 'alice',
      content: 'card: reply',
      createdAt: 1100,
      extraTags: const [
        ['e', threadIdRoot, '', 'reply'],
      ],
    ),
    _textMsg(id: 'plain', pubkey: 'alice', content: 'plain', createdAt: 1200),
  ];

  testWidgets('an extension draws a card under a channel message', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildTestable(
        messages: events,
        extraOverrides: [
          buzzExtensionsProvider.overrideWithValue([
            _FaultyExtension(),
            _CardExtension(),
          ]),
        ],
      ),
    );
    await tester.pumpAndSettle();
    // A faulty extension is reported and doesn't keep the next from drawing.
    expect(tester.takeException(), isNotNull);
    expect(find.text('$_channelId/$threadIdRoot/null'), findsOneWidget);
    expect(find.textContaining('$_channelId/plain'), findsNothing);
  });

  testWidgets('an extension draws a card under a thread reply', (tester) async {
    await tester.pumpWidget(
      _buildTestable(
        messages: events,
        threadReplies: {
          threadIdRoot: [events[1]],
        },
        extraOverrides: [
          buzzExtensionsProvider.overrideWithValue([_CardExtension()]),
        ],
        home: ThreadDetailPage(
          threadHead: formatTimeline(events).first,
          allMessages: formatTimeline(events),
          channelId: _channelId,
          currentPubkey: 'self',
          isMember: true,
          isArchived: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('$_channelId/$threadIdR1/$threadIdRoot'), findsOneWidget);
  });
}
