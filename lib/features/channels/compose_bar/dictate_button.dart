part of '../compose_bar.dart';

/// Starts dictation. On Android, a long press chooses the language, which the
/// button names unless it follows the device.
class _DictateButton extends ConsumerWidget {
  const _DictateButton({required this.onPressed});

  final VoidCallback? onPressed;

  Future<void> _chooseLanguage(BuildContext context, WidgetRef ref) async {
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final current = ref.read(dictationLanguageProvider);
    final choice = ref.read(dictationLanguageProvider.notifier);
    final picked = await showMenu<(DictationLanguage?,)>(
      context: context,
      // Keep the keyboard, and the composer with it, where it is.
      requestFocus: false,
      position: RelativeRect.fromRect(
        button.localToGlobal(Offset.zero, ancestor: overlay) & button.size,
        Offset.zero & overlay.size,
      ),
      items: [
        for (final language in [null, ...DictationLanguage.values])
          CheckedPopupMenuItem(
            value: (language,),
            checked: language == current,
            child: Text(language?.label ?? 'Automatic'),
          ),
      ],
    );
    if (picked != null) choice.choose(picked.$1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choosesLanguage = defaultTargetPlatform == TargetPlatform.android;
    final language = choosesLanguage
        ? ref.watch(dictationLanguageProvider)
        : null;
    final button = IconButton(
      tooltip: language == null ? 'Dictate' : 'Dictate in ${language.label}',
      style: _composerIconStyle,
      icon: Badge(
        isLabelVisible: language != null,
        // Clear of the microphone.
        alignment: AlignmentDirectional.topStart,
        offset: const Offset(-14, -8),
        label: ExcludeSemantics(
          child: Text(language?.name.toUpperCase() ?? ''),
        ),
        backgroundColor: context.colors.primary,
        textColor: context.colors.onPrimary,
        child: const Icon(BuzzIcons.mic, size: 24),
      ),
      onPressed: onPressed,
      onLongPress: choosesLanguage && onPressed != null
          ? () => unawaited(_chooseLanguage(context, ref))
          : null,
    );
    if (!choosesLanguage) return button;
    return Semantics(
      onLongPressHint: 'choose dictation language',
      child: TooltipTheme(
        // A tooltip would claim the long press.
        data: const TooltipThemeData(triggerMode: TooltipTriggerMode.manual),
        child: button,
      ),
    );
  }
}
