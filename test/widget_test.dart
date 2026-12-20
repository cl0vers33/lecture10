import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:local_store/main.dart';
import 'package:local_store/services/notes_repository.dart';
import 'package:local_store/services/prefs_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // 测试环境没有 path_provider 平台通道，这里直接用 FFI 开内存库注入。
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(kNotesDdl);
    NotesRepository.debugOverrideDatabase(db);
  });

  tearDownAll(() async {
    final db = await NotesRepository.instance.database;
    await db.close();
  });

  test('主题解析：未设置或非法值都兜底成跟随系统', () {
    expect(PrefsService.parseThemeMode(null), ThemeMode.system);
    expect(PrefsService.parseThemeMode('foo'), ThemeMode.system);
    expect(PrefsService.parseThemeMode('dark'), ThemeMode.dark);
  });

  test('CRUD 全通：新增 → 查询 → 置顶 → 编辑 → 删除', () async {
    final repo = NotesRepository.instance;

    final id = await repo.insertNote(title: '买《Flutter实战》', body: '第11章文件与网络');
    final inserted = await repo.listNotes();
    expect(inserted.map((n) => n.id), contains(id));

    // 置顶后应排到第一条
    await repo.setPinned(id, true);
    final pinned = await repo.listNotes();
    expect(pinned.first.id, id);
    expect(pinned.first.pinned, isTrue);

    await repo.updateNote(id, title: '买《Flutter实战·第二版》', body: '');
    final updated = await repo.listNotes();
    expect(updated.first.title, '买《Flutter实战·第二版》');

    expect(await repo.deleteNote(id), 1);
    final after = await repo.listNotes();
    expect(after.any((n) => n.id == id), isFalse);
  });

  testWidgets('切换深色主题后立即生效并写入偏好', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const LocalStoreApp(initialThemeMode: ThemeMode.light),
    );
    // 列表页在加载时会有无限循环的进度指示器，这里不用 pumpAndSettle。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 底部导航切到设置页
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('深色'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final sp = await SharedPreferences.getInstance();
    expect(sp.getString(PrefsService.kThemeModeKey), 'dark');
  });
}
