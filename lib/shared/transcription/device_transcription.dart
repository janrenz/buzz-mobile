import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'dictation_language.dart';

/// Whether this Android build bundles a recognizer. `scripts/android-dictation.sh`
/// puts one in; the define makes the composer offer it.
const _androidDictation = bool.fromEnvironment('BUZZ_ANDROID_DICTATION');

/// Stands in for the build-time define in tests.
@visibleForTesting
bool? debugAndroidDictationOverride;

/// Whether the composer offers Dictate on this platform.
bool get offersDictation => switch (defaultTargetPlatform) {
  TargetPlatform.iOS => true,
  TargetPlatform.android => debugAndroidDictationOverride ?? _androidDictation,
  _ => false,
};

/// On-device recognition of a finalized local audio file.
abstract interface class DeviceTranscription {
  Future<bool> isAvailable();
  Future<void> prepare();
  Future<String> transcribe(String path);
  Future<void> cancel();
}

/// A recognizer that can be told which unusual words to expect.
abstract interface class VocabularyTranscription {
  set vocabulary(List<String> words);
}

/// Each capture owns an independent cancellation token.
final deviceTranscriptionProvider = Provider<DeviceTranscription Function()>(
  (ref) =>
      () => NativeDeviceTranscription(
        language: ref.read(dictationLanguageProvider)?.name,
      ),
);

class NativeDeviceTranscription
    implements DeviceTranscription, VocabularyTranscription {
  NativeDeviceTranscription({this.language});

  /// Language code to recognize, or null to go by the device's languages.
  /// Only Android's recognizer takes one.
  final String? language;
  static const _channel = MethodChannel('buzz/transcription');
  final _id = const Uuid().v4();
  @override
  List<String> vocabulary = const [];
  @override
  Future<bool> isAvailable() async =>
      await _channel.invokeMethod<bool>('isAvailable', {
        'language': language,
      }) ??
      false;
  @override
  Future<void> prepare() =>
      _channel.invokeMethod('prepare', {'id': _id, 'language': language});
  @override
  Future<String> transcribe(String path) async =>
      (await _channel.invokeMethod<String>('transcribe', {
        'id': _id,
        'path': path,
        'vocabulary': vocabulary,
        'language': language,
      }))?.trim() ??
      '';
  @override
  Future<void> cancel() => _channel.invokeMethod('cancel', {'id': _id});
}
