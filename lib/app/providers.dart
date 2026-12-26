import 'dart:async';
import 'dart:convert';

import '../features/practice/domain/tutor.dart';
import '../features/world/domain/ramen_visit.dart';
import '../features/world/domain/town_stop.dart';
import '../features/world/data/local_journal.dart';
import '../features/world/domain/town_journal.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:drift/drift.dart' show BooleanExpressionOperators;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/database/app_database.dart';
import '../features/practice/domain/scene_session.dart';
import '../features/practice/domain/intent_coach.dart';
import '../features/practice/domain/ink_trip.dart';
import '../features/practice/domain/dialogue.dart';
import '../features/practice/domain/echo.dart';
import '../features/practice/data/android_voice_buffer.dart';
import '../features/ocr/data/offline_microphone.dart';
import '../features/ocr/data/asset_glyph_repository.dart';
import '../features/ocr/domain/glyph_model.dart';
import '../features/grammar/domain/sample_audio.dart';
import '../features/grammar/data/android_sample_player.dart';

import '../features/analysis/data/catalog_sentence_preview.dart';
import '../features/analysis/data/supabase_ai_coach_repository.dart';
import '../features/analysis/data/supabase_grammar_analysis_repository.dart';
import '../features/analysis/domain/ai_coach.dart';

import '../features/analysis/domain/grammar_analysis.dart';
import '../features/analysis/domain/sentence_preview.dart';
import '../features/auth/data/auth_repositories.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/auth/domain/authenticate.dart';
import '../features/auth/domain/request_password_reset.dart';
import '../features/auth/domain/resend_confirmation.dart';
import '../features/auth/domain/sign_out.dart';
import '../features/auth/domain/update_password.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/email_verification_controller.dart';
import '../features/auth/presentation/password_reset_controller.dart';
import '../features/auth/presentation/sign_out_controller.dart';
import '../features/auth/presentation/update_password_controller.dart';
import '../features/grammar/data/cached_grammar_repository.dart';
import '../features/grammar/data/grammar_sources.dart';
import '../features/grammar/domain/grammar_catalog.dart';
import '../features/grammar/domain/grammar_point.dart';
import '../features/grammar/domain/grammar_repository.dart';
import '../features/grammar/domain/search_grammar.dart';
import '../features/learning/data/learning_sync.dart';
import '../features/learning/data/local_learning_repository.dart';
import '../features/learning/domain/learning_overview.dart';
import '../features/learning/domain/learning_repository.dart';
import '../features/learning/domain/note.dart';
import '../features/learning/data/signed_out_learning_repository.dart';
import '../features/learning/domain/personal_repository.dart';
import '../features/learning/domain/journey.dart';
import '../features/learning/domain/save_note.dart';
import '../features/learning/domain/watch_notebook_notes.dart';
import '../features/learning/presentation/learning_controller.dart';
import '../features/learning/presentation/note_controller.dart';
import '../features/ocr/data/method_channel_speech_repository.dart';
import '../features/ocr/data/mlkit_ocr_repository.dart';
import '../features/ocr/domain/ocr_draft.dart';
import '../features/ocr/domain/speech_draft.dart';
import '../features/practice/data/local_practice_storage_repository.dart';
import '../features/practice/data/stitch_demo_practice.dart';
import '../features/practice/data/supabase_practice_sync.dart';
import '../features/practice/domain/demo_practice.dart';
import '../features/practice/domain/practice_storage.dart';
import '../features/settings/domain/app_settings_repository.dart';
import '../features/settings/domain/companion.dart';
import '../features/settings/domain/japanese_packs.dart';
import '../features/settings/presentation/japanese_packs_controller.dart';
import '../features/settings/presentation/theme_controller.dart';
import 'config.dart';

final startDemoPracticeProvider = Provider<StartDemoPractice>(
  (ref) => const StartDemoPractice(StitchDemoPractice()),
);

final onDeviceGrammarDetectorProvider = Provider<OnDeviceGrammarDetector>(
  (ref) => const OnDeviceGrammarDetector(),
);

final previewSentenceProvider = Provider<PreviewSentence>(
  (ref) => PreviewSentence(
    OnDeviceSentencePreview(
      ref.watch(grammarRepositoryProvider),
      detector: ref.watch(onDeviceGrammarDetectorProvider),
    ),
  ),
);

final ocrRepositoryProvider = Provider<OcrRepository>((ref) {
  final repo = MlKitOcrRepository();
  ref.onDispose(() => unawaited(repo.dispose()));
  return repo;
});

final scanJapaneseTextProvider = Provider<ScanJapaneseText>(
  (ref) => ScanJapaneseText(ref.watch(ocrRepositoryProvider)),
);

final practiceEchoProvider = Provider<PracticeEcho>(
  (ref) => const PracticeEcho(AndroidVoiceBuffer()),
);
final readPrintedGlyphProvider = Provider<ReadPrintedGlyph>(
  (_) => const ReadPrintedGlyph(AssetGlyphRepository()),
);

final speakTurnProvider = Provider<SpeakTurn>(
  (ref) => const SpeakTurn(AndroidMicrophone()),
);
// Other input fields may sync their text. Keep speech confined to local dialogues.
final localSpeechAvailableProvider = Provider<bool>((ref) => false);
final speechRepositoryProvider = Provider<SpeechRepository>(
  (ref) => MethodChannelSpeechRepository(),
);

final listenJapaneseSpeechProvider = Provider<ListenJapaneseSpeech>(
  (ref) => ListenJapaneseSpeech(ref.watch(speechRepositoryProvider)),
);

// OCR text and learner answers leave the device only when connected and explicitly opted in.
final grammarAnalysisRepositoryProvider = Provider<GrammarAnalysisRepository?>((
  ref,
) {
  if (!ref.watch(configProvider).cloudAnalysisEnabled) return null;
  return SupabaseGrammarAnalysisRepository(Supabase.instance.client);
});

final aiCoachRepositoryProvider = Provider<AiCoachRepository?>((ref) {
  if (!ref.watch(configProvider).cloudAnalysisEnabled) return null;
  return SupabaseAiCoachRepository(Supabase.instance.client);
});

final evaluateLearnerSentenceProvider = Provider<EvaluateLearnerSentence?>((
  ref,
) {
  final repo = ref.watch(aiCoachRepositoryProvider);
  if (repo == null) return null;
  return EvaluateLearnerSentence(repo);
});

final askGrammarCoachProvider = Provider<AskGrammarCoach?>((ref) {
  final repo = ref.watch(aiCoachRepositoryProvider);
  if (repo == null) return null;
  return AskGrammarCoach(repo);
});

final explainPracticeMistakeProvider = Provider<ExplainPracticeMistake?>((ref) {
  final repo = ref.watch(aiCoachRepositoryProvider);
  if (repo == null) return null;
  return ExplainPracticeMistake(repo);
});

final getDialogueHintProvider = Provider<GetDialogueHint?>((ref) {
  final repo = ref.watch(aiCoachRepositoryProvider);
  if (repo == null) return null;
  return GetDialogueHint(repo);
});

final analyzeGrammarSentenceProvider = Provider<AnalyzeGrammarSentence?>((ref) {
  final repo = ref.watch(grammarAnalysisRepositoryProvider);
  if (repo == null) return null;
  return AnalyzeGrammarSentence(repo, ref.watch(grammarRepositoryProvider));
});

final analysisQuotaProvider = FutureProvider.autoDispose<AnalysisQuotaStatus?>((
  ref,
) async {
  ref.watch(userProvider.select((session) => session.valueOrNull?.id));
  final repo = ref.watch(grammarAnalysisRepositoryProvider);
  if (repo == null) return null;
  return GetAnalysisQuota(repo)();
});

final readTripInkProvider = Provider<ReadTripInk>((_) => const ReadTripInk());
final samplePackProvider = Provider<bool>(
  (_) => const bool.fromEnvironment('BUNLY_SAMPLE_PACK'),
);
final listenToSampleProvider = Provider<ListenToSample>(
  (_) => ListenToSample(AndroidSamplePlayer()),
);

final intentCoachProvider = Provider<IntentCoach>(
  (ref) => IntentCoach(LocalIntentModel().predict),
);

// No implicit network bridge, even in a debug or USB demonstration build.
final sceneBridgeProvider = Provider<SceneBridge?>((ref) => null);

final tutorLessonProvider = Provider<TutorLesson?>((ref) => null);
final worldVisitProvider = Provider<RamenVisit?>((ref) {
  if (!const bool.fromEnvironment('BUNLY_WORLD_PREVIEW') ||
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android) {
    return null;
  }
  final lesson = ref.watch(tutorLessonProvider);
  final owner = ref.watch(userProvider.select((u) => u.valueOrNull?.id));
  if (lesson == null || owner == null) return null;
  return RamenVisit(
    lesson,
    TownStop.ramen,
    LocalJournal(
      ref.watch(databaseProvider),
      ref.watch(configProvider).namespace,
      owner,
    ),
  );
});
final worldJournalProvider = FutureProvider.autoDispose<TownJournal>((
  ref,
) async {
  final journal = ref.watch(worldVisitProvider)?.journal;
  return journal == null ? const TownJournal() : journal.read();
});
final tutorProgressProvider = FutureProvider<Map<String, TutorCheckpoint>>((
  ref,
) async {
  final lesson = ref.watch(tutorLessonProvider);
  return lesson == null ? {} : lesson.progress();
});
final tutorVoiceProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(speakTurnProvider).enabled(false),
);

final sceneStoreProvider = Provider<SceneStore?>((ref) => null);
final checkpointProvider = FutureProvider.autoDispose<LessonCheckpoint?>(
  (ref) async => ref.watch(sceneStoreProvider)?.read(),
);

final configProvider = Provider<AppConfig>((ref) => const AppConfig());
final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final appSettingsRepositoryProvider = Provider<AppSettingsRepository?>(
  (ref) => null,
);

final japanesePackRepositoryProvider = Provider<JapanesePackRepository?>(
  (ref) => null,
);

final ensureJapanesePacksProvider = Provider<EnsureJapanesePacks?>((ref) {
  final repo = ref.watch(japanesePackRepositoryProvider);
  return repo == null ? null : EnsureJapanesePacks(repo);
});

final japanesePacksControllerProvider =
    StateNotifierProvider<JapanesePacksController, JapanesePacksState>(
      (ref) => JapanesePacksController(
        ref.watch(ensureJapanesePacksProvider),
        onSpeechReady: () => ref.invalidate(tutorVoiceProvider),
      ),
    );

final customizeCompanionProvider = Provider<CustomizeCompanion?>((ref) => null);

final companionProvider = FutureProvider<Companion>((ref) async {
  final useCase = ref.watch(customizeCompanionProvider);
  if (useCase == null) return const Companion();
  return useCase.load();
});

final themeControllerProvider =
    StateNotifierProvider<ThemeController, AppThemePreference>(
      (ref) => ThemeController(ref.watch(appSettingsRepositoryProvider)),
    );

final themeModeProvider = Provider<ThemeMode>((ref) {
  return switch (ref.watch(themeControllerProvider)) {
    AppThemePreference.system => ThemeMode.system,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.dark => ThemeMode.dark,
  };
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(configProvider).connected) {
    final repo = SupabaseAuthRepository(Supabase.instance.client);
    ref.onDispose(repo.dispose);
    return repo;
  }
  return DemoAuthRepository();
});

final userProvider = StreamProvider<AppUser?>((ref) async* {
  final repository = ref.watch(authRepositoryProvider);
  yield repository.currentUser;
  yield* repository.changes;
});

final passwordRecoveryProvider = StreamProvider<bool>((ref) {
  return ref.watch(authRepositoryProvider).recoveryEvents;
});

final authControllerProvider =
    StateNotifierProvider.autoDispose<AuthController, AsyncValue<String?>>(
      (ref) => AuthController(Authenticate(ref.watch(authRepositoryProvider))),
    );

final emailVerificationControllerProvider =
    StateNotifierProvider.autoDispose<
      EmailVerificationController,
      AsyncValue<String?>
    >(
      (ref) => EmailVerificationController(
        ResendConfirmation(ref.watch(authRepositoryProvider)),
      ),
    );

final passwordResetControllerProvider =
    StateNotifierProvider.autoDispose<
      PasswordResetController,
      AsyncValue<bool>
    >(
      (ref) => PasswordResetController(
        RequestPasswordReset(ref.watch(authRepositoryProvider)),
      ),
    );

final updatePasswordControllerProvider =
    StateNotifierProvider.autoDispose<
      UpdatePasswordController,
      AsyncValue<bool>
    >((ref) {
      final repo = ref.watch(authRepositoryProvider);
      return UpdatePasswordController(UpdatePassword(repo), repo);
    });

final signOutControllerProvider =
    StateNotifierProvider.autoDispose<SignOutController, AsyncValue<void>>(
      (ref) => SignOutController(SignOut(ref.watch(authRepositoryProvider))),
    );

final grammarRepositoryProvider = Provider.autoDispose<GrammarRepository>((
  ref,
) {
  // Recreate on account/session changes so no old request can populate a new UI.
  ref.watch(userProvider);
  final config = ref.watch(configProvider);
  return CachedGrammarRepository(
    ref.watch(databaseProvider),
    config.connected
        ? SupabaseGrammarSource(Supabase.instance.client)
        : AssetGrammarSource(),
    config.namespace,
  );
});
final catalogProvider = FutureProvider.autoDispose<GrammarCatalog>(
  (ref) => SearchGrammar(ref.watch(grammarRepositoryProvider))(),
);

typedef GrammarFilter = ({String query, String? level, String? category});
// Opening the full catalog without a query is a navigation choice, not a filter.
final grammarBrowseProvider = StateProvider.autoDispose<bool>((ref) {
  ref.watch(userProvider.select((session) => session.valueOrNull?.id));
  return false;
});

final grammarFilterProvider = StateProvider.autoDispose<GrammarFilter>((ref) {
  ref.watch(userProvider.select((session) => session.valueOrNull?.id));
  return (query: '', level: null, category: null);
});
final filteredGrammarProvider =
    Provider.autoDispose<AsyncValue<List<GrammarPoint>>>((ref) {
      final filter = ref.watch(grammarFilterProvider);
      return ref
          .watch(catalogProvider)
          .whenData(
            (catalog) => filterGrammar(
              catalog.points,
              query: filter.query,
              level: filter.level,
              category: filter.category,
            ),
          );
    });

final learningRepositoryProvider = Provider.autoDispose<LearningRepository>((
  ref,
) {
  final user = ref.watch(userProvider).valueOrNull;
  if (user == null) return const SignedOutLearningRepository();
  final config = ref.watch(configProvider);
  return LocalLearningRepository(
    ref.watch(databaseProvider),
    namespace: config.namespace,
    ownerId: user.id,
    queueRemote: config.syncLearning,
  );
});
final notesProvider = StreamProvider.autoDispose.family<List<Note>, String>(
  (ref, grammarId) =>
      ref.watch(learningRepositoryProvider).watchNotes(grammarId),
);
final notebookNotesProvider = StreamProvider.autoDispose<List<Note>>(
  (ref) => WatchNotebookNotes(ref.watch(learningRepositoryProvider))(),
);
final noteConflictsProvider = StreamProvider.autoDispose<List<NoteConflict>>((
  ref,
) {
  final user = ref.watch(userProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  if (!ref.watch(configProvider).syncLearning) return Stream.value(const []);
  final repo = ref.watch(learningRepositoryProvider);
  if (repo is LocalLearningRepository) {
    return repo.watchNoteConflicts();
  }
  return Stream.value(const []);
});
final noteControllerProvider =
    StateNotifierProvider.autoDispose<NoteController, AsyncValue<void>>(
      (ref) => NoteController(SaveNote(ref.watch(learningRepositoryProvider))),
    );

final personalRepositoryProvider = Provider.autoDispose<PersonalRepository>(
  (ref) => ref.watch(learningRepositoryProvider) as PersonalRepository,
);
final profileProvider = StreamProvider.autoDispose<UserProfile>(
  (ref) => ref.watch(personalRepositoryProvider).watchProfile(),
);
final learningSummaryProvider = StreamProvider.autoDispose<LearningSummary>(
  (ref) => ref.watch(personalRepositoryProvider).watchSummary(),
);
final learningOverviewProvider =
    Provider.autoDispose<AsyncValue<LearningOverview>>((ref) {
      final catalog = ref.watch(catalogProvider);
      final summary = ref.watch(learningSummaryProvider);
      if (catalog.hasError) {
        return AsyncError(catalog.error!, catalog.stackTrace!);
      }
      if (summary.hasError) {
        return AsyncError(summary.error!, summary.stackTrace!);
      }
      if (catalog.isLoading ||
          summary.isLoading ||
          !catalog.hasValue ||
          !summary.hasValue) {
        return const AsyncLoading();
      }
      return AsyncData(
        const BuildLearningOverview()(
          catalog.requireValue.points,
          summary.requireValue,
        ),
      );
    });
final learningControllerProvider =
    StateNotifierProvider.autoDispose<LearningController, AsyncValue<void>>(
      (ref) => LearningController(
        UpdateLearning(ref.watch(personalRepositoryProvider)),
      ),
    );

final practiceStorageRepositoryProvider =
    Provider.autoDispose<PracticeStorageRepository>((ref) {
      final user = ref.watch(userProvider).valueOrNull;
      if (user == null) throw StateError('A session is required');
      final config = ref.watch(configProvider);
      return LocalPracticeStorageRepository(
        ref.watch(databaseProvider),
        namespace: config.namespace,
        ownerId: user.id,
        queueRemote: config.syncLearning,
      );
    });

final cachedQuestionsProvider =
    FutureProvider.autoDispose<List<CuratedPracticeQuestion>>((ref) async {
      final user = ref.watch(userProvider).valueOrNull;
      if (user == null) return const [];
      final config = ref.watch(configProvider);
      final storage = ref.watch(practiceStorageRepositoryProvider);
      final existing = await storage.loadCachedQuestions();
      if (existing.isNotEmpty ||
          config.syncLearning ||
          storage is! LocalPracticeStorageRepository) {
        return existing;
      }
      final raw = await rootBundle.loadString(
        'assets/data/practice_questions.json',
      );
      final decoded = (jsonDecode(raw) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(practiceQuestionFromJson)
          .toList(growable: false);
      if (decoded.isEmpty) return existing;
      await storage.replaceCachedQuestions(decoded);
      return storage.loadCachedQuestions();
    });

final practiceAttemptsProvider =
    StreamProvider.autoDispose<List<PracticeAttemptEntry>>((ref) {
      final user = ref.watch(userProvider).valueOrNull;
      if (user == null) return Stream.value(const []);
      return ref.watch(practiceStorageRepositoryProvider).watchAttempts();
    });

final journeyProvider = Provider.autoDispose
    .family<AsyncValue<List<JourneyChapter>>, String>((ref, level) {
      final catalog = ref.watch(catalogProvider);
      final checkpoints = ref.watch(tutorProgressProvider);
      final summary = ref.watch(learningSummaryProvider);
      final questions = ref.watch(cachedQuestionsProvider);
      final attempts = ref.watch(practiceAttemptsProvider);
      final sources = [catalog, checkpoints, summary, questions, attempts];
      for (final source in sources) {
        if (source.hasError) {
          return AsyncError(source.error!, source.stackTrace!);
        }
      }
      if (sources.any((s) => !s.hasValue)) return const AsyncLoading();
      return AsyncData(
        buildJourney(
          level: level,
          points: catalog.requireValue.points,
          checkpoints: checkpoints.requireValue,
          summary: summary.requireValue,
          bank: questions.requireValue,
          attempts: attempts.requireValue,
        ),
      );
    });

final reviewStatesProvider = StreamProvider.autoDispose<List<ReviewStateEntry>>(
  (ref) {
    final user = ref.watch(userProvider).valueOrNull;
    if (user == null) return Stream.value(const []);
    return ref.watch(practiceStorageRepositoryProvider).watchReviewStates();
  },
);

final dueReviewStatesProvider =
    StreamProvider.autoDispose<List<ReviewStateEntry>>((ref) {
      final user = ref.watch(userProvider).valueOrNull;
      if (user == null) return Stream.value(const []);
      return WatchDueReviewStates(ref.watch(practiceStorageRepositoryProvider))(
        () => DateTime.now().toUtc(),
      );
    });

final practiceSyncProvider = Provider.autoDispose<PracticeSync?>((ref) {
  final config = ref.watch(configProvider);
  final user = ref.watch(userProvider).valueOrNull;
  if (!config.syncLearning || user == null) return null;
  final storage = ref.watch(practiceStorageRepositoryProvider);
  if (storage is! LocalPracticeStorageRepository) return null;
  final remote = SupabasePracticeRemote(
    Supabase.instance.client,
    url: config.supabaseUrl,
    key: config.supabaseAnonKey,
    ownerId: user.id,
  );
  ref.onDispose(() => unawaited(remote.dispose()));
  final sync = PracticeSync(
    ref.watch(databaseProvider),
    remote,
    storage,
    namespace: config.namespace,
    ownerId: user.id,
  );
  ref.onDispose(sync.stop);
  return sync;
});

final learningSyncProvider = Provider.autoDispose<LearningSync?>((ref) {
  final config = ref.watch(configProvider);
  final user = ref.watch(userProvider).valueOrNull;
  if (!config.syncLearning || user == null) return null;
  final remote = SupabaseLearningRemote(
    Supabase.instance.client,
    url: config.supabaseUrl,
    key: config.supabaseAnonKey,
    ownerId: user.id,
  );
  ref.onDispose(() => unawaited(remote.dispose()));
  final sync = LearningSync(
    ref.watch(databaseProvider),
    remote,
    namespace: config.namespace,
    ownerId: user.id,
  );
  ref.onDispose(sync.stop);
  return sync;
});
final pendingSyncProvider = StreamProvider.autoDispose<int>((ref) {
  final config = ref.watch(configProvider);
  final user = ref.watch(userProvider).valueOrNull;
  if (!config.syncLearning || user == null) return Stream.value(0);
  final db = ref.watch(databaseProvider);
  return (db.select(db.syncOutbox)..where(
        (r) =>
            r.namespace.equals(config.namespace) &
            r.ownerId.equals(user.id) &
            r.conflictPayload.isNull(),
      ))
      .watch()
      .map((rows) => rows.length);
});
