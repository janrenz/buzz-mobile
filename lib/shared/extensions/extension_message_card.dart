import 'package:buzz_extension_api/buzz_extension_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/theme.dart';
import 'app_extension_host.dart';
import 'extension_registry.dart';

/// What the first interested extension draws under a chat message, or nothing.
class ExtensionMessageCard extends HookConsumerWidget {
  const ExtensionMessageCard({
    required this.id,
    required this.channelId,
    required this.pubkey,
    required this.createdAt,
    required this.content,
    required this.rootId,
    super.key,
  });

  final String id;
  final String channelId;
  final String pubkey;
  final int createdAt;
  final String content;
  final String? rootId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extensions = ref.watch(buzzExtensionsProvider);
    // The same widget until the message changes, so a row that rebuilds
    // doesn't ask the extensions again.
    final card = useMemoized(() {
      if (extensions.isEmpty) return null;
      final host = ref.read(extensionHostProvider);
      final message = ExtensionMessage(
        id: id,
        channelId: channelId,
        pubkey: pubkey,
        createdAt: createdAt,
        content: content,
        rootId: rootId,
      );
      for (final extension in extensions) {
        try {
          final card = extension.messageCard(host, message);
          if (card != null) return card;
        } catch (error, stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'buzz extensions',
              context: ErrorDescription(
                'while extension ${extension.id} read a message',
              ),
            ),
          );
        }
      }
      return null;
    }, [extensions, id, channelId, pubkey, createdAt, content, rootId]);
    if (card == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Grid.xxs),
      child: card,
    );
  }
}
