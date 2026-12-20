import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:local_store/models/note.dart';
import 'package:local_store/services/notes_export_service.dart';
import 'package:local_store/services/notes_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(kNotesDdl);
    NotesRepository.debugOverrideDatabase(db);
  });

  tearDownAll(() async {
    final db = await NotesRepository.instance.database;
    await db.close();
  });

  test('搜索：关键词只命中标题/正文包含它的记录', () async {
    final repo = NotesRepository.instance;
    await repo.insertNote(title: '复习 sqflite', body: '建表与迁移');
    await repo.insertNote(title: '跑步 5 公里', body: '久坐要活动');

    final hit = await repo.listNotes(keyword: 'sqflite');
    expect(hit.length, 1);
    expect(hit.first.title, '复习 sqflite');

    // 正文命中同样算
    final bodyHit = await repo.listNotes(keyword: '久坐');
    expect(bodyHit.length, 1);
    expect(bodyHit.first.title, '跑步 5 公里');
  });

  test('搜索：注入串被当成普通值，不会放行全表', () async {
    final repo = NotesRepository.instance;
    final injected = await repo.listNotes(keyword: "' OR '1'='1");
    expect(injected, isEmpty);
  });

  test('搜索：空结果返回空列表', () async {
    final repo = NotesRepository.instance;
    expect(await repo.listNotes(keyword: '不存在的关键词'), isEmpty);
  });

  test('导出：JSON 快照包含条数与全部字段', () {
    final notes = [
      Note(
        id: 1,
        title: '买《Flutter实战·第二版》',
        body: '文件/网络/原理篇',
        pinned: true,
        updatedAt: DateTime(2026, 12, 20, 10, 30),
      ),
    ];

    final payload = NotesExportService.buildPayload(notes);
    expect(payload['count'], 1);
    expect(payload['exportedAt'], isA<String>());

    final exported = payload['notes'] as List<Object?>;
    expect(exported.length, 1);
    final first = exported.first as Map<String, Object?>;
    expect(first['title'], '买《Flutter实战·第二版》');
    expect(first['pinned'], isTrue);
  });
}
