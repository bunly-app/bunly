import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import '../domain/scene_session.dart';

class LocalSceneStore implements SceneStore {
  LocalSceneStore(this.db, this.space, this.owner);
  final AppDatabase db;
  final String space, owner;
  @override
  Future<LessonCheckpoint?> read() async {
    final row =
        await (db.select(db.personalRecords)..where(
              (t) =>
                  t.namespace.equals(space) &
                  t.ownerId.equals(owner) &
                  t.entityTable.equals('local_scene') &
                  t.recordId.equals('museum'),
            ))
            .getSingleOrNull();
    if (row == null || row.payload == 'null') return null;
    try {
      final data = jsonDecode(row.payload);
      return data is Map<String, dynamic> ? LessonCheckpoint.parse(data) : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(LessonCheckpoint? point) async {
    await db
        .into(db.personalRecords)
        .insertOnConflictUpdate(
          PersonalRecordsCompanion.insert(
            namespace: space,
            ownerId: owner,
            entityTable: 'local_scene',
            recordId: 'museum',
            payload: jsonEncode(point?.toJson() ?? const {'completed': true}),
          ),
        );
  }
}

class UsbSceneBridge implements SceneBridge {
  Future<String> _request(String op, Map<String, Object> body) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2)
      ..findProxy = (_) => 'DIRECT';
    try {
      final req = await client.postUrl(Uri.parse('http://127.0.0.1:38765/$op'));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final response = await req.close().timeout(const Duration(seconds: 3));
      if (response.statusCode != 200) throw const FormatException();
      return await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 2));
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<String> publish(LessonCheckpoint point) async {
    final code = await _request('publish', point.toJson());
    if (!RegExp(r'^[0-9]{8}$').hasMatch(code)) throw const FormatException();
    return code;
  }

  @override
  Future<String> status(String code) => _request('status', {'code': code});
  @override
  Future<void> cancel(String code) async {
    await _request('cancel', {'code': code});
  }
}
