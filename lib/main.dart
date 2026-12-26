import 'features/practice/domain/tutor.dart';
import 'features/practice/data/local_tutor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/bunly_app.dart';
import 'app/config.dart';
import 'app/providers.dart';
import 'features/practice/data/local_scene.dart';
import 'features/settings/data/android_japanese_pack_repository.dart';
import 'features/settings/data/local_app_settings_repository.dart';
import 'features/settings/data/local_companion_store.dart';
import 'features/settings/domain/companion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Montserrat',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  try {
    final config = AppConfig.fromEnvironment();
    if (config.connected && const bool.fromEnvironment('BUNLY_WORLD_CHECK')) {
      throw StateError('World checks require demo mode');
    }
    if (config.connected &&
        kReleaseMode &&
        !config.supabaseUrl.startsWith('https://')) {
      throw ArgumentError('Release connections require HTTPS');
    }
    if (config.connected) {
      await Supabase.initialize(
        url: config.supabaseUrl,
        anonKey: config.supabaseAnonKey,
      );
    }
    runApp(
      ProviderScope(
        overrides: [
          configProvider.overrideWithValue(config),
          customizeCompanionProvider.overrideWith((ref) {
            final owner = ref.watch(
              userProvider.select((s) => s.asData?.value?.id),
            );
            if (owner == null) return null;
            return CustomizeCompanion(
              LocalCompanionStore(
                ref.watch(databaseProvider),
                config.namespace,
                owner,
              ),
            );
          }),
          tutorLessonProvider.overrideWith((ref) {
            // Keep unreviewed lessons in debug and explicit preview builds.
            if (!kDebugMode &&
                !const bool.fromEnvironment('BUNLY_TUTOR_PREVIEW')) {
              return null;
            }
            final owner = ref.watch(
              userProvider.select((user) => user.valueOrNull?.id),
            );
            if (owner == null) return null;
            return TutorLesson(
              LocalTutorStore(
                ref.watch(databaseProvider),
                config.namespace,
                owner,
              ),
            );
          }),
          sceneStoreProvider.overrideWith((ref) {
            final user = ref.watch(userProvider).valueOrNull;
            return user == null
                ? null
                : LocalSceneStore(
                    ref.watch(databaseProvider),
                    config.namespace,
                    user.id,
                  );
          }),
          appSettingsRepositoryProvider.overrideWith(
            (ref) => LocalAppSettingsRepository(ref.watch(databaseProvider)),
          ),
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            japanesePackRepositoryProvider.overrideWithValue(
              const AndroidJapanesePackRepository(),
            ),
        ],
        child: const BunlyApp(),
      ),
    );
  } catch (_) {
    // Never display configuration values or credentials in startup errors.
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Không thể khởi động. Kiểm tra cấu hình và hướng dẫn thiết lập Bunly.',
            ),
          ),
        ),
      ),
    );
  }
}
