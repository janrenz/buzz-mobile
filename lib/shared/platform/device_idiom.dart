import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('buzz/device_idiom');

final _iPad = ValueNotifier<bool>(true);

/// Notifies when the device idiom arrives, shortly after launch.
ValueListenable<bool> get deviceIdiomListenable => _iPad;

/// Whether this iOS device is an iPad, as UIKit reports it.
///
/// A large iPhone, or a foldable one opened up, can have an iPad-sized
/// window, so the iPad's layout asks the device, not only the window. Without a native answer (tests, other platforms) the window
/// alone decides, as before.
bool get deviceIsIPad =>
    defaultTargetPlatform != TargetPlatform.iOS || _iPad.value;

/// Learns the device idiom once at launch. It never holds up the first
/// frame: until it answers, the window alone decides.
Future<void> loadDeviceIdiom() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
  try {
    _iPad.value = await _channel.invokeMethod<bool>('isPad') ?? true;
  } on MissingPluginException {
    // Keep the window-size behavior.
  } on PlatformException {
    // Keep the window-size behavior.
  }
}

/// Sets the idiom in tests.
@visibleForTesting
set debugDeviceIsIPad(bool value) => _iPad.value = value;
