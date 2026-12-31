part of '../message_actions.dart';

class _ReadAloudTile extends ConsumerWidget {
  final TimelineMessage message;

  const _ReadAloudTile({required this.message});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(readAloudProvider) == message.id;
    final parts = reading ? const <String>[] : speakableText(message.content);
    if (!reading && parts.isEmpty) return const SizedBox.shrink();
    return ListTile(
      leading: AppListRowIcon(reading ? BuzzIcons.volumeX : BuzzIcons.volume2),
      title: Text(reading ? 'Stop reading' : 'Read aloud'),
      onTap: () async {
        if (!_selectMessageAction(context)) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final notifier = ref.read(readAloudProvider.notifier);
        if (reading) return notifier.stop();
        if (await notifier.read(message.id, parts)) return;
        messenger?.showFeedbackSnackBar(
          const SnackBar(
            content: Text('This device can’t read messages aloud'),
          ),
          kind: ToastKind.error,
        );
      },
    );
  }
}
