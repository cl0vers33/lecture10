import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/note.dart';

/// 导出服务：把数据库里的全部备忘录写成一份 JSON 文件。
///
/// 和数据库同台演示"文件 vs 数据库"两种存储：
///   - 数据库负责"按条件查"；
///   - 文件负责"整体导出/备份"，一次写一份快照。
class NotesExportService {
  NotesExportService._();

  static final NotesExportService instance = NotesExportService._();

  static const String kExportFileName = 'notes_export.json';

  /// 读出文档目录 -> 整文件覆盖写入 -> 返回绝对路径。
  Future<String> exportAll(List<Note> notes) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, kExportFileName));
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(buildPayload(notes)),
    );
    return file.path;
  }

  /// 导出内容的纯函数版本，便于测试（不接触文件系统）。
  static Map<String, Object?> buildPayload(List<Note> notes) {
    return {
      'exportedAt': DateTime.now().toIso8601String(),
      'count': notes.length,
      'notes': notes
          .map(
            (note) => {
              'id': note.id,
              'title': note.title,
              'body': note.body,
              'pinned': note.pinned,
              'updatedAt': note.updatedAt.toIso8601String(),
            },
          )
          .toList(),
    };
  }
}
