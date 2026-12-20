import 'package:flutter/material.dart';

import '../models/note.dart';
import '../services/notes_export_service.dart';
import '../services/notes_repository.dart';
import 'note_edit_page.dart';

/// 备忘录列表：新增、查看、编辑、删除、置顶（步骤二）
/// + 关键词搜索、导出 JSON（步骤三）。
class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _searchController = TextEditingController();

  List<Note> _notes = const [];
  String _keyword = '';
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  /// 请求序号：输入快时防止旧查询结果覆盖新结果。
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    try {
      final notes = await NotesRepository.instance.listNotes(keyword: _keyword);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _notes = notes;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  void _onKeywordChanged(String value) {
    setState(() {
      _keyword = value;
      _loading = true;
    });
    _load();
  }

  void _clearKeyword() {
    _searchController.clear();
    _onKeywordChanged('');
  }

  Future<void> _openEditor({Note? note}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => NoteEditPage(note: note)),
    );
    if (saved == true) {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(note == null ? '已新增 1 条备忘录' : '已保存修改')),
      );
    }
  }

  Future<void> _togglePinned(Note note) async {
    await NotesRepository.instance.setPinned(note.id, !note.pinned);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(note.pinned ? '已取消置顶' : '已置顶')),
    );
  }

  Future<void> _delete(Note note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除备忘录'),
        content: Text('确定删除「${note.title}」吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await NotesRepository.instance.deleteNote(note.id);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已删除「${note.title}」')));
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final notes = await NotesRepository.instance.listNotes();
      final path = await NotesExportService.instance.exportAll(notes);
      if (!mounted) return;
      setState(() => _exporting = false);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导出完成'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('已把 ${notes.length} 条备忘录写成 JSON 文件：'),
              const SizedBox(height: 8),
              SelectableText(
                path,
                style: const TextStyle(fontSize: 12, height: 1.5),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('备忘录'),
        actions: [
          IconButton(
            tooltip: '导出 JSON',
            onPressed: _exporting ? null : _export,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('新建'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onKeywordChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '按标题或正文搜索',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _keyword.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清除',
                        onPressed: _clearKeyword,
                        icon: const Icon(Icons.clear),
                      ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final error = _error;
    if (error != null) {
      return _MessageState(
        icon: Icons.error_outline,
        title: '数据库打不开',
        message: error,
        action: FilledButton(onPressed: _load, child: const Text('重试')),
      );
    }

    if (_notes.isEmpty) {
      final searching = _keyword.trim().isNotEmpty;
      return _MessageState(
        icon: searching ? Icons.search_off : Icons.note_alt_outlined,
        title: searching ? '没有匹配的备忘录' : '还没有备忘录',
        message: searching
            ? '没有标题或正文包含「$_keyword」的记录。\n换个关键词，或点右侧清除再试。'
            : '点右下角「新建」写下第一条。\n数据保存在本机数据库，关掉应用也不会丢。',
        action: searching
            ? OutlinedButton(
                onPressed: _clearKeyword,
                child: const Text('清除关键词'),
              )
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: _notes.length,
        itemBuilder: (context, index) {
          final note = _notes[index];
          return _NoteTile(
            note: note,
            onTap: () => _openEditor(note: note),
            onTogglePinned: () => _togglePinned(note),
            onDelete: () => _delete(note),
          );
        },
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.onTap,
    required this.onTogglePinned,
    required this.onDelete,
  });

  final Note note;
  final VoidCallback onTap;
  final VoidCallback onTogglePinned;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = note.body.trim();
    return ListTile(
      onTap: onTap,
      leading: Icon(
        note.pinned ? Icons.push_pin : Icons.article_outlined,
        color: note.pinned ? theme.colorScheme.primary : null,
      ),
      title: Text(
        note.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: note.pinned ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        '${body.isEmpty ? '（无正文）' : body}\n${_formatTime(note.updatedAt)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: PopupMenuButton<String>(
        tooltip: '更多操作',
        onSelected: (value) {
          switch (value) {
            case 'pin':
              onTogglePinned();
            case 'edit':
              onTap();
            case 'delete':
              onDelete();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'pin',
            child: Text(note.pinned ? '取消置顶' : '置顶'),
          ),
          const PopupMenuItem(value: 'edit', child: Text('编辑')),
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
