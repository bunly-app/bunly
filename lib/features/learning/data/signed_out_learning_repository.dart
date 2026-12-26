import '../domain/learning_repository.dart';
import '../domain/note.dart';
import '../domain/personal_repository.dart';

/// Riverpod can refresh listeners before the old navigator is disposed.
/// Never open a database or reuse another user's repository during that frame.
class SignedOutLearningRepository
    implements LearningRepository, PersonalRepository {
  const SignedOutLearningRepository();

  @override
  Stream<List<Note>> watchNotes(String grammarId) => Stream.value(const []);
  @override
  Stream<List<Note>> watchAllNotes() => Stream.value(const []);
  @override
  Stream<UserProfile> watchProfile() => Stream.value(const UserProfile());
  @override
  Stream<LearningSummary> watchSummary() =>
      Stream.value(const LearningSummary({}, {}));

  Future<void> _reject() => Future.error(StateError('A session is required'));
  @override
  Future<void> saveProfile(UserProfile profile) => _reject();
  @override
  Future<void> saveNote(Note note) => _reject();
  @override
  Future<void> deleteNote(String noteId) => _reject();
  @override
  Future<void> setSaved(String grammarId, bool saved) => _reject();
  @override
  Future<void> setStatus(String grammarId, LearningStatus status) => _reject();
}
