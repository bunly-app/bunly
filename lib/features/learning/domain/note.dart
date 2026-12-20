class Note {
  const Note({
    required this.id,
    required this.grammarId,
    required this.content,
    required this.updatedAt,
  });
  final String id;
  final String grammarId;
  final String content;
  final DateTime updatedAt;
}

class NoteConflict {
  const NoteConflict({
    required this.noteId,
    required this.grammarId,
    required this.localContent,
    required this.localUpdatedAt,
    required this.remoteContent,
    required this.remoteUpdatedAt,
    required this.remoteRevision,
    required this.operationId,
    required this.pendingThrough,
    required this.localDeleted,
    required this.remoteDeleted,
  });

  final String noteId;
  final String grammarId;
  final String localContent;
  final DateTime localUpdatedAt;
  final String remoteContent;
  final DateTime remoteUpdatedAt;
  final int remoteRevision;
  final String operationId;
  final int pendingThrough;
  final bool localDeleted;
  final bool remoteDeleted;

  bool sameVersion(NoteConflict other) =>
      noteId == other.noteId &&
      grammarId == other.grammarId &&
      remoteRevision == other.remoteRevision &&
      operationId == other.operationId &&
      pendingThrough == other.pendingThrough &&
      localDeleted == other.localDeleted &&
      remoteDeleted == other.remoteDeleted &&
      localContent == other.localContent &&
      localUpdatedAt == other.localUpdatedAt &&
      remoteContent == other.remoteContent &&
      remoteUpdatedAt == other.remoteUpdatedAt;
}
