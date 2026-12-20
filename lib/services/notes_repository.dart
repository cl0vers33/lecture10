import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/note.dart';

/// notes 表建表语句（与《实践指南十》5.1 一致）。
///
/// 表结构一旦上线就不要直接改 DDL：加列必须升 version 并在 onUpgrade 里迁移，
/// 否则老用户 upgrade 时两个回调都不跑，查询直接报 no such column（EX24 的病）。
const String kNotesDdl =
    'CREATE TABLE notes('
    'id INTEGER PRIMARY KEY AUTOINCREMENT, '
    'title TEXT NOT NULL, '
    'body TEXT, '
    'pinned INT DEFAULT 0, '
    'updatedAt TEXT)';

/// 数据库版本。本作业只有 v1；扩展练习（迁移实验）才升到 2。
const int kDbVersion = 1;

/// 备忘录数据访问层：所有 sqflite 调用都集中在这里，页面不直接碰 SQL。
///
/// 选型说明（三问）：
///   1. 很多条结构化记录；
///   2. 需要按关键词条件查询、按置顶/时间排序；
///   3. 不敏感。
/// 结论：落在 sqflite 这一格。
class NotesRepository {
  NotesRepository._();

  static final NotesRepository instance = NotesRepository._();

  static Database? _db;

  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// 懒加载单例连接，避免每页 open 一次。
  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final db = await _open();
    _db = db;
    return db;
  }

  Future<Database> _open() async {
    // 桌面端 sqflite 没有原生实现，需切到 FFI 工厂；Android/iOS 保持默认。
    if (_isDesktop) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String path;
    if (_isDesktop) {
      // 桌面端数据库放在应用私有支持目录，等价于手机端的 getDatabasesPath()。
      final dir = await getApplicationSupportDirectory();
      path = p.join(dir.path, 'notes.db');
    } else {
      path = p.join(await getDatabasesPath(), 'notes.db');
    }

    return openDatabase(
      path,
      version: kDbVersion,
      onCreate: (db, version) async {
        await db.execute(kNotesDdl);
      },
    );
  }

  /// 查询列表：置顶优先，同组内按更新时间倒序。
  Future<List<Note>> listNotes({String keyword = ''}) async {
    final db = await database;
    final kw = keyword.trim();
    final rows = kw.isEmpty
        ? await db.query('notes', orderBy: 'pinned DESC, updatedAt DESC')
        : await db.query(
            'notes',
            // 参数化查询：用户输入只作为值传入，永远拼不进 SQL 语句（EX23 的病）
            where: 'title LIKE ? OR body LIKE ?',
            whereArgs: ['%$kw%', '%$kw%'],
            orderBy: 'pinned DESC, updatedAt DESC',
          );
    return rows.map(Note.fromMap).toList();
  }

  Future<int> insertNote({required String title, required String body}) async {
    final db = await database;
    return db.insert('notes', {
      'title': title,
      'body': body,
      'pinned': 0,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateNote(int id, {required String title, required String body}) async {
    final db = await database;
    return db.update(
      'notes',
      {
        'title': title,
        'body': body,
        'updatedAt': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> setPinned(int id, bool pinned) async {
    final db = await database;
    return db.update(
      'notes',
      {'pinned': pinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteNote(int id) async {
    final db = await database;
    return db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> count() async {
    final db = await database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM notes');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// 仅供测试：注入内存数据库，绕开 path_provider（测试环境没有平台通道）。
  @visibleForTesting
  static void debugOverrideDatabase(Database? db) {
    _db = db;
  }
}
