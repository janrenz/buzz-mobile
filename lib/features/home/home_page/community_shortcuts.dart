part of '../home_page.dart';

/// The shortcut that moves [by] communities along, or null when there is
/// nowhere to go. It asks the gate first, as every community switch does.
VoidCallback? _stepCommunity(
  WidgetRef ref,
  String? communityId,
  bool Function(_Intent) mayDisturb,
  int by,
) {
  if (OrganizationEnvironment.enabled) return null;
  final communities = ref.read(communityListProvider).value ?? const [];
  final active = communities.indexWhere((c) => c.id == communityId);
  if (communities.length < 2 || active < 0) return null;
  final target = communities[(active + by) % communities.length];
  return () {
    if (!mayDisturb(const _SwitchCommunity())) return;
    unawaited(
      ref.read(communityListProvider.notifier).switchCommunity(target.id),
    );
  };
}

/// Switches to the community at [index]; false when there is none, so the
/// key falls through.
bool _switchToCommunity(
  WidgetRef ref,
  bool Function(_Intent) mayDisturb,
  int index,
) {
  if (OrganizationEnvironment.enabled) return false;
  final communities = ref.read(communityListProvider).value ?? const [];
  if (index >= communities.length) return false;
  if (!mayDisturb(const _SwitchCommunity())) return true;
  unawaited(
    ref
        .read(communityListProvider.notifier)
        .switchCommunity(communities[index].id),
  );
  return true;
}

/// The community avatar menu that leads every top-level page header.
Widget _communityMenuButton({
  required List<({String label, String symbol, VoidCallback onPressed})>
  actions,
  required String? icon,
  required String name,
  required String? relayUrl,
  required bool Function() mayOpen,
}) => defaultTargetPlatform == TargetPlatform.iOS
    ? IosMessageCreateButton(
        actions: actions,
        dividerBefore: OrganizationEnvironment.enabled ? const {} : const {1},
        avatarUrl: icon,
        avatarInitial: name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        accessibilityLabel: 'Community menu',
        width: buzzNavigationActionSize,
        height: buzzNavigationActionSize,
        plain: false,
      )
    : AndroidExpandingMenuButton(
        label: 'Community menu',
        mayOpen: mayOpen,
        actions: actions,
        dividerBefore: OrganizationEnvironment.enabled ? const {} : const {1},
        width: androidNavigationActionSize,
        height: androidNavigationActionSize,
        trigger: CommunityAvatar(
          name: name,
          relayUrl: relayUrl,
          size: buzzNavigationAvatarSize,
        ),
      );

/// The community menu's actions; null ones are left out.
List<({String label, String symbol, VoidCallback onPressed})>
_communityActions({
  required VoidCallback switchCommunity,
  required VoidCallback? invite,
  required VoidCallback agents,
  required VoidCallback? appearance,
  required VoidCallback settings,
}) => [
  // An internal build reaches only its organization's community.
  if (!OrganizationEnvironment.enabled)
    (
      label: 'Switch community',
      symbol: 'arrow.left.arrow.right',
      onPressed: switchCommunity,
    ),
  if (invite != null)
    (label: 'Invite', symbol: 'person.badge.plus', onPressed: invite),
  (label: 'Agents', symbol: 'agent', onPressed: agents),
  if (appearance != null)
    (
      label: 'Appearance',
      symbol: 'circle.lefthalf.filled',
      onPressed: appearance,
    ),
  (label: 'Settings', symbol: 'gearshape', onPressed: settings),
];
