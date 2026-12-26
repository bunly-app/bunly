import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/japanese_packs.dart';

class JapanesePacksController extends StateNotifier<JapanesePacksState> {
  JapanesePacksController(this._ensurePacks, {this.onSpeechReady})
    : super(
        _ensurePacks == null
            ? const JapanesePacksState.unsupported()
            : const JapanesePacksState.initial(),
      );

  final EnsureJapanesePacks? _ensurePacks;
  final void Function()? onSpeechReady;

  bool _autoStarted = false;
  Future<bool>? _handwritingFuture;
  Future<bool>? _speechFuture;

  Future<void> ensureAll() async {
    if (_ensurePacks == null || _autoStarted) return;
    _autoStarted = true;
    await Future.wait([
      ensurePack(JapanesePackKind.handwriting),
      ensurePack(JapanesePackKind.speech),
    ]);
  }

  Future<bool> ensurePack(JapanesePackKind kind, {bool forceRetry = false}) {
    final ensurePacks = _ensurePacks;
    if (ensurePacks == null) return Future.value(false);

    if (state.pack(kind).isReady) return Future.value(true);

    final active = switch (kind) {
      JapanesePackKind.handwriting => _handwritingFuture,
      JapanesePackKind.speech => _speechFuture,
    };
    if (active != null) return active;

    final future = _runInstall(ensurePacks, kind);
    switch (kind) {
      case JapanesePackKind.handwriting:
        _handwritingFuture = future;
      case JapanesePackKind.speech:
        _speechFuture = future;
    }
    return future.whenComplete(() {
      switch (kind) {
        case JapanesePackKind.handwriting:
          _handwritingFuture = null;
        case JapanesePackKind.speech:
          _speechFuture = null;
      }
    });
  }

  Future<bool> _runInstall(
    EnsureJapanesePacks ensurePacks,
    JapanesePackKind kind,
  ) async {
    _updatePack(
      kind,
      const JapanesePackProgress(status: JapanesePackStatus.checking),
    );

    try {
      final installed = await ensurePacks.isInstalled(kind);
      if (!mounted) return false;
      if (installed) {
        _updatePack(
          kind,
          const JapanesePackProgress(status: JapanesePackStatus.ready),
        );
        if (kind == JapanesePackKind.speech) onSpeechReady?.call();
        return true;
      }

      _updatePack(
        kind,
        const JapanesePackProgress(status: JapanesePackStatus.downloading),
      );
      final ok = await ensurePacks.install(
        kind,
        onProgress: (progress, stage) {
          if (!mounted) return;
          final status = stage == 'installing'
              ? JapanesePackStatus.installing
              : JapanesePackStatus.downloading;
          _updatePack(
            kind,
            JapanesePackProgress(status: status, progress: progress),
          );
        },
      );
      if (!mounted) return false;
      if (ok) {
        _updatePack(
          kind,
          const JapanesePackProgress(status: JapanesePackStatus.ready),
        );
        if (kind == JapanesePackKind.speech) onSpeechReady?.call();
        return true;
      }
      _updatePack(
        kind,
        JapanesePackProgress(
          status: JapanesePackStatus.failed,
          errorMessage: _failureMessage(kind),
        ),
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      _updatePack(
        kind,
        JapanesePackProgress(
          status: JapanesePackStatus.failed,
          errorMessage: _failureMessage(kind),
        ),
      );
      return false;
    }
  }

  Future<void> retryPack(JapanesePackKind kind) async {
    if (_ensurePacks == null) return;
    if (mounted) {
      state = state.copyWith(bannerDismissed: false);
    }
    await ensurePack(kind, forceRetry: true);
  }

  Future<void> retryMissing() async {
    if (_ensurePacks == null) return;
    if (mounted) {
      state = state.copyWith(bannerDismissed: false);
    }
    final tasks = <Future<bool>>[];
    if (!state.handwriting.isReady) {
      tasks.add(ensurePack(JapanesePackKind.handwriting, forceRetry: true));
    }
    if (!state.speech.isReady) {
      tasks.add(ensurePack(JapanesePackKind.speech, forceRetry: true));
    }
    if (tasks.isNotEmpty) {
      await Future.wait(tasks);
    }
  }

  void dismissBanner() {
    if (!mounted) return;
    state = state.copyWith(bannerDismissed: true);
  }

  void _updatePack(JapanesePackKind kind, JapanesePackProgress progress) {
    if (!mounted) return;
    state = switch (kind) {
      JapanesePackKind.handwriting => state.copyWith(handwriting: progress),
      JapanesePackKind.speech => state.copyWith(speech: progress),
    };
  }

  static String _failureMessage(JapanesePackKind kind) => switch (kind) {
    JapanesePackKind.handwriting =>
      'Chưa tải được gói viết tay tiếng Nhật. Kiểm tra mạng rồi thử lại.',
    JapanesePackKind.speech =>
      'Chưa tải được gói nhận giọng tiếng Nhật trên máy. Kiểm tra mạng rồi thử lại.',
  };
}
