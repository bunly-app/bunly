import 'package:flutter/services.dart';
import '../domain/echo.dart';

class AndroidVoiceBuffer implements VoiceBuffer {
  const AndroidVoiceBuffer();
  static const _channel = MethodChannel('app.bunly.bunly/echo');
  @override
  Future<Take> apply(TakeAction action) async {
    final data = await _channel.invokeMapMethod<String, dynamic>(action.name);
    final mode = TakeMode.values.firstWhere(
      (v) => v.name == data?['mode'],
      orElse: () => TakeMode.failed,
    );
    return Take(
      mode,
      milliseconds: ((data?['ms'] as int?) ?? 0).clamp(0, 10100),
      peak: ((data?['peak'] as int?) ?? 0).clamp(0, 32768),
    );
  }
}
