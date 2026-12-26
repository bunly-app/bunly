enum JapanesePackKind { handwriting, speech }

enum JapanesePackStatus {
  idle,
  checking,
  downloading,
  installing,
  ready,
  failed,
  unsupported,
}

typedef JapanesePackProgressCallback =
    void Function(double? progress, String stage);

class JapanesePackProgress {
  const JapanesePackProgress({
    this.status = JapanesePackStatus.idle,
    this.progress,
    this.errorMessage,
  });

  final JapanesePackStatus status;
  final double? progress;
  final String? errorMessage;

  bool get isReady => status == JapanesePackStatus.ready;
  bool get isWorking =>
      status == JapanesePackStatus.checking ||
      status == JapanesePackStatus.downloading ||
      status == JapanesePackStatus.installing;
  bool get canRetry =>
      status == JapanesePackStatus.failed || status == JapanesePackStatus.idle;
  bool get isSupported => status != JapanesePackStatus.unsupported;

  JapanesePackProgress copyWith({
    JapanesePackStatus? status,
    double? progress,
    bool clearProgress = false,
    String? errorMessage,
    bool clearError = false,
  }) => JapanesePackProgress(
    status: status ?? this.status,
    progress: clearProgress ? null : (progress ?? this.progress),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

class JapanesePacksState {
  const JapanesePacksState({
    required this.handwriting,
    required this.speech,
    this.bannerDismissed = false,
  });

  const JapanesePacksState.unsupported()
    : handwriting = const JapanesePackProgress(
        status: JapanesePackStatus.unsupported,
      ),
      speech = const JapanesePackProgress(
        status: JapanesePackStatus.unsupported,
      ),
      bannerDismissed = false;

  const JapanesePacksState.initial()
    : handwriting = const JapanesePackProgress(),
      speech = const JapanesePackProgress(),
      bannerDismissed = false;

  final JapanesePackProgress handwriting;
  final JapanesePackProgress speech;
  final bool bannerDismissed;

  bool get isSupported => handwriting.isSupported || speech.isSupported;
  bool get allReady => handwriting.isReady && speech.isReady;
  bool get anyWorking => handwriting.isWorking || speech.isWorking;
  bool get anyFailed =>
      handwriting.status == JapanesePackStatus.failed ||
      speech.status == JapanesePackStatus.failed;

  JapanesePackProgress pack(JapanesePackKind kind) => switch (kind) {
    JapanesePackKind.handwriting => handwriting,
    JapanesePackKind.speech => speech,
  };

  JapanesePacksState copyWith({
    JapanesePackProgress? handwriting,
    JapanesePackProgress? speech,
    bool? bannerDismissed,
  }) => JapanesePacksState(
    handwriting: handwriting ?? this.handwriting,
    speech: speech ?? this.speech,
    bannerDismissed: bannerDismissed ?? this.bannerDismissed,
  );
}

abstract interface class JapanesePackRepository {
  Future<bool> isHandwritingInstalled();
  Future<bool> installHandwriting();
  Future<bool> isSpeechInstalled();
  Future<bool> installSpeech({JapanesePackProgressCallback? onProgress});
}

class EnsureJapanesePacks {
  const EnsureJapanesePacks(this._repository);

  final JapanesePackRepository _repository;

  Future<bool> isInstalled(JapanesePackKind kind) => switch (kind) {
    JapanesePackKind.handwriting => _repository.isHandwritingInstalled(),
    JapanesePackKind.speech => _repository.isSpeechInstalled(),
  };

  Future<bool> install(
    JapanesePackKind kind, {
    JapanesePackProgressCallback? onProgress,
  }) => switch (kind) {
    JapanesePackKind.handwriting => _repository.installHandwriting(),
    JapanesePackKind.speech => _repository.installSpeech(
      onProgress: onProgress,
    ),
  };
}
