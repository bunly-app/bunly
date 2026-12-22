import 'package:flutter/services.dart';

import '../domain/sample_audio.dart';

class AndroidSamplePlayer implements VariableSpeedPlayer {
  static const _channel = MethodChannel('app.bunly.bunly/samples');
  @override
  Future<bool> playSlowly(String clip) async =>
      await _channel.invokeMethod<bool>('play', {'id': clip, 'slow': true}) ??
      false;

  @override
  Future<bool> play(String clip) async =>
      await _channel.invokeMethod<bool>('play', {'id': clip}) ?? false;

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
