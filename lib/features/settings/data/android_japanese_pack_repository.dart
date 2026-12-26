import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/japanese_packs.dart';

class AndroidJapanesePackRepository implements JapanesePackRepository {
  const AndroidJapanesePackRepository();

  static const _inkChannel = MethodChannel('app.bunly.bunly/ink');
  static const _speechChannel = MethodChannel('app.bunly.bunly/speech');
  static const _progressChannel = MethodChannel(
    'app.bunly.bunly/speech_progress',
  );

  @override
  Future<bool> isHandwritingInstalled() async {
    try {
      return await _inkChannel
              .invokeMethod<bool>('ready')
              .timeout(const Duration(seconds: 30)) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  @override
  Future<bool> installHandwriting() async {
    try {
      return await _inkChannel
              .invokeMethod<bool>('download')
              .timeout(const Duration(seconds: 180)) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  @override
  Future<bool> isSpeechInstalled() async {
    try {
      return await _speechChannel
              .invokeMethod<bool>('available', {'locale': 'ja-JP'})
              .timeout(const Duration(seconds: 15)) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  @override
  Future<bool> installSpeech({JapanesePackProgressCallback? onProgress}) async {
    if (onProgress != null) {
      _progressChannel.setMethodCallHandler((call) async {
        if (call.method != 'progress') return;
        final args = call.arguments;
        if (args is Map) {
          final progress = (args['progress'] as num?)?.toDouble();
          final stage = args['stage'] as String? ?? 'downloading';
          onProgress(progress, stage);
        }
      });
    }
    try {
      return await _speechChannel
              .invokeMethod<bool>('installJapanese')
              .timeout(const Duration(seconds: 300)) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } on TimeoutException {
      return false;
    } finally {
      if (onProgress != null) {
        _progressChannel.setMethodCallHandler(null);
      }
    }
  }
}
