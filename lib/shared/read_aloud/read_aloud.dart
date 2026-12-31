import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Whether this platform can read messages aloud.
bool get offersReadAloud => defaultTargetPlatform == TargetPlatform.android;

/// The id of the message being read aloud, or null when none is.
final readAloudProvider = NotifierProvider<ReadAloudNotifier, String?>(
  ReadAloudNotifier.new,
);

/// Reads one message at a time with the device's own speech engine, so no
/// text leaves the device through the app.
class ReadAloudNotifier extends Notifier<String?> {
  static const _channel = MethodChannel('buzz/read_aloud');

  @override
  String? build() {
    _channel.setMethodCallHandler((call) async {
      // A reading that was replaced may still report its end.
      if (call.method == 'finished' && call.arguments == state) state = null;
    });
    ref.onDispose(() => _channel.setMethodCallHandler(null));
    return null;
  }

  /// Reads [parts] in order, replacing any other reading. Returns false when
  /// the device can't read them.
  Future<bool> read(String messageId, List<String> parts) async {
    state = messageId;
    try {
      await _channel.invokeMethod<bool>('speak', {
        'id': messageId,
        'parts': parts,
      });
      return true;
    } on PlatformException {
      if (ref.mounted && state == messageId) state = null;
      return false;
    }
  }

  Future<void> stop() async {
    state = null;
    await _channel.invokeMethod<void>('stop');
  }
}
