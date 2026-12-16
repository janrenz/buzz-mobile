import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'grid.dart';
import 'text_theme.dart';
import '../platform/device_idiom.dart';

const _fontFamily = 'Inter';
const _messageLetterSpacing = -0.45;

final sheetActionTextStyle = messageBodyTextStyle.copyWith(
  fontSize: 16,
  height: 21 / 16,
);

final compactSheetActionTextStyle = sheetActionTextStyle.copyWith(
  fontSize: 14,
  fontWeight: FontWeight.w500,
  height: 17.5 / 14,
);

/// Avatar size for full channel and thread messages.
const messageAvatarSize = 36.0;

/// Avatar size for conversation-oriented Activity rows.
const activityAvatarSize = Grid.xl;
const activityBadgeSize = Grid.sm;
const activityBadgeIconSize = Grid.xs;
const activityBadgeGap = Grid.quarter;

/// Avatar size for compact message-result rows.
const compactMessageAvatarSize = 42.0;

/// Horizontal space between a message avatar and its content.
const messageAvatarContentGap = Grid.twelve;

/// Horizontal inset shared by bubble text and its author line.
const messageBubbleHorizontalInset = 14.0;
const messageBubbleVerticalInset = 10.0;

/// Maximum text-bubble width relative to the screen, including padding.
const messageTextMaxWidthFraction = 3 / 4;

/// Longest a text bubble may grow on wide windows, including padding, so
/// lines stay readable on tablets and in landscape.
const messageTextMaxWidthCap = 680.0;

/// The widest a text bubble may be in a window of [windowWidth].
double messageTextMaxWidth(double windowWidth) => deviceIsIPad
    ? math.min(
        windowWidth * messageTextMaxWidthFraction,
        messageTextMaxWidthCap,
      )
    : windowWidth * messageTextMaxWidthFraction;

/// Space below a message row. On the iPad consecutive bubbles get room to
/// breathe (6 pt inside a run, 8 pt after its last bubble); phones keep the
/// tight stack of 1 and 2 pt.
double messageRowGap({required bool endsRun}) {
  final iPad = deviceIsIPad;
  if (iPad) return endsRun ? Grid.xxs : Grid.half + Grid.quarter;
  return endsRun ? Grid.quarter : Grid.quarter / 2;
}

/// Base typography for message content.
const messageBodyTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 17,
  fontWeight: FontWeight.w400,
  height: 23 / 17,
  letterSpacing: _messageLetterSpacing,
);

/// Shared by the composer and chat bubbles so their line spacing matches.
final chatBodyTextStyle = messageBodyTextStyle.copyWith(
  fontSize: 16,
  height: 21 / 16,
);

/// Message author names: 15sp semibold on a 17sp line height.
const messageUsernameTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 15,
  fontWeight: FontWeight.w600,
  height: 17 / 15,
  letterSpacing: 0,
);

/// Secondary author metadata: 15sp regular on a tight 17sp line height.
const messageMetadataTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 15,
  fontWeight: FontWeight.w400,
  height: 17 / 15,
  letterSpacing: 0,
);

/// Message timestamps: 13.1sp regular, one step below 15sp author names.
const messageTimestampTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 13.1,
  fontWeight: FontWeight.w400,
  height: 17 / 13.1,
  letterSpacing: 0,
);

/// Reaction counts: 13.1sp medium on a 17sp line height.
const reactionCountTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 13.1,
  fontWeight: FontWeight.w500,
  height: 17 / 13.1,
  letterSpacing: 0,
);

/// Channel and thread titles share the medium title role.
const channelTitleTextStyle = titleMediumTextStyle;

const messageBylineTextStyle = bodyExtraSmallTextStyle;
const messageCaptionTextStyle = messageTimestampTextStyle;

/// Primary labels in compact content lists.
const contentListTitleTextStyle = messageUsernameTextStyle;

/// Titles shared by Home channel rows and Solo chat rows.
const navigationChatTitleTextStyle = TextStyle(
  fontFamily: _fontFamily,
  letterSpacing: _messageLetterSpacing,
  fontSize: 17,
  height: 20 / 15,
  fontWeight: FontWeight.w500,
);

/// Secondary copy in compact content lists.
const contentListBodyTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 13.1,
  fontWeight: FontWeight.w400,
  height: 17 / 13.1,
  letterSpacing: 0,
);

/// Filter chip labels use a tighter 15sp Inter treatment.
const filterChipTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 15,
  fontWeight: FontWeight.w400,
  height: 1,
  letterSpacing: 0,
);

/// Search fields use the primary 15sp body treatment.
const searchInputTextStyle = bodyLargeTextStyle;

/// Inbox names share the preview metrics with one step more weight.
final activityUsernameTextStyle = chatBodyTextStyle.copyWith(
  fontWeight: FontWeight.w500,
);

/// Activity timestamps share the compact message timestamp treatment.
const activityTimestampTextStyle = messageTimestampTextStyle;

/// Activity context labels: 13.1sp medium on a 17sp line height.
const activityContextTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 13.1,
  fontWeight: FontWeight.w500,
  height: 17 / 13.1,
  letterSpacing: 0,
);

/// Activity message previews use the primary message copy style.
const activityPreviewTextStyle = bodyLargeTextStyle;

/// Inventory labels shared by Solo and Team navigation sections.
const navigationSectionTextStyle = TextStyle(
  fontFamily: _fontFamily,
  fontSize: 15,
  height: 20 / 15,
  fontWeight: FontWeight.w500,
);

TextStyle navigationBucketHeadingStyle(BuildContext context) =>
    navigationChatTitleTextStyle.copyWith(
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface,
    );
