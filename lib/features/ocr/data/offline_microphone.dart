import 'package:flutter/services.dart';
import '../../practice/domain/dialogue.dart';

class AndroidMicrophone
    implements
        OfflineMicrophone,
        SampleRecognizer,
        TurnControl,
        MicrophonePermission {
  @override
  Future<MicrophoneAccess> checkJapanesePermission() async {
    try {
      final status = await _channel.invokeMethod<String>(
        'checkJapanesePermission',
      );
      return MicrophoneAccess.values
              .where((v) => v.name == status)
              .firstOrNull ??
          MicrophoneAccess.unavailable;
    } on Exception {
      return MicrophoneAccess.unavailable;
    }
  }

  Future<void> _control(String name) async {
    try {
      await _channel.invokeMethod<void>(name);
    } on Exception {
      return;
    }
  }

  @override
  Future<void> stopTurn() => _control('stopJapanese');
  @override
  Future<void> releaseModel() => _control('releaseJapanese');

  @override
  Future<String?> recognizeSample() async {
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>(
        'sampleJapanese',
      );
      return data?['text'] as String?;
    } on Exception {
      return null;
    }
  }

  const AndroidMicrophone();
  static const _channel = MethodChannel('app.bunly.bunly/speech');
  @override
  Future<bool> installed(String locale) async {
    try {
      return await _channel.invokeMethod<bool>('available', {
            'locale': locale,
          }) ??
          false;
    } on Exception {
      return false;
    }
  }

  @override
  Future<String?> listen(String locale) async {
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>(
        'listenTurn',
        {'locale': locale},
      );
      return data?['text'] as String?;
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on Exception {
      return;
    }
  }
}
