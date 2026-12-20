import 'package:flutter/material.dart';

import '../models/note.dart';
import '../services/notes_repository.dart';

/// 新增 / 编辑备忘录。
///
/// 表单校验复用第 8 课的写法：`GlobalKey<FormState>` + validator，
/// validate() 不通过就 return，不发数据库请求。
class NoteEditPage extends StatefulWidget {
  const NoteEditPage({super.key, this.note});

  /// null 表示新增，否则是编辑。
  final Note? note;

  @override
  State<NoteEditPage> createState() => _NoteEditPageState();
}

class _NoteEditPageState extends State<NoteEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  bool _saving = false;

  bool get _isEditing => widget.note != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _bodyController = TextEditingController(text: widget.note?.body ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '标题不能为空';
    if (text.length > 40) return '标题不超过 40 个字';
    return null;
  }

  String? _validateBody(String? value) {
    final text = (value ?? '').trim();
    if (text.length > 200) return '正文不超过 200 个字';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    final repo = NotesRepository.instance;
    try {
      if (_isEditing) {
        await repo.updateNote(widget.note!.id, title: title, body: body);
      } else {
        await repo.insertNote(title: title, body: body);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? '编辑备忘录' : '新建备忘录')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              autofocus: !_isEditing,
              maxLength: 40,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: '标题',
                hintText: '例如：复习 sqflite 的 CRUD',
                border: OutlineInputBorder(),
              ),
              validator: _validateTitle,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bodyController,
              minLines: 4,
              maxLines: 8,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: '正文（可选）',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              validator: _validateBody,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? '保存中…' : '保存'),
            ),
          ],
        ),
      ),
    );
  }
}
