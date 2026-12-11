part of '../home_page.dart';

/// The narrowest window that gives Home the whole workspace in landscape:
/// iPads in landscape.
const _landscapeTabletWidth = 1100.0;

/// New, beside the tabs.
Widget _newMessageButton(
  List<({String label, String symbol, VoidCallback? onPressed})>
  creationActions,
  bool Function() mayCover, {
  double size = mobileTabBarHeight,
}) => defaultTargetPlatform == TargetPlatform.iOS
    ? IosMessageCreateButton(
        key: const ValueKey('home-bottom-new'),
        actions: creationActions,
        icon: 'compose',
        dividerBefore: const {3},
        accessibilityLabel: 'New message',
        width: size,
        height: size,
        plain: false,
      )
    : AndroidExpandingMenuButton(
        key: const ValueKey('home-bottom-new'),
        label: 'New message',
        actions: creationActions,
        mayOpen: mayCover,
        dividerBefore: const {3},
        width: size,
        height: size,
        trigger: const Icon(BuzzIcons.edit),
        blurBackground: true,
        floating: true,
      );
