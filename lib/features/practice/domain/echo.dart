enum TakeMode { empty, recording, ready, playing, permission, failed }

enum TakeAction { start, stop, clear, replay, state }

class Take {
  const Take(this.mode, {this.milliseconds = 0, this.peak = 0});
  final TakeMode mode;
  final int milliseconds, peak;
  bool get busy => mode == TakeMode.recording || mode == TakeMode.playing;
  bool get recorded => mode == TakeMode.ready || mode == TakeMode.playing;
}

abstract interface class VoiceBuffer {
  Future<Take> apply(TakeAction action);
}

class PracticeEcho {
  const PracticeEcho(this.buffer);
  final VoiceBuffer buffer;
  Future<Take> call(TakeAction action) async {
    try {
      return await buffer.apply(action);
    } on Exception {
      return const Take(TakeMode.failed);
    }
  }
}
