import 'package:flutter/material.dart';

import '../services/prefs_service.dart';

/// 设置页：主题记忆（步骤一）。
///
/// 主题状态由根部 LocalStoreApp 持有，本页只负责"展示当前值 + 上报修改"，
/// 这样切换后 MaterialApp 能立刻用新 themeMode 重建，不需要重启。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          const _SectionTitle('外观'),
          RadioGroup<ThemeMode>(
            groupValue: themeMode,
            onChanged: _onChanged,
            child: const Column(
              children: [
                RadioListTile<ThemeMode>(
                  value: ThemeMode.system,
                  title: Text('跟随系统'),
                  subtitle: Text('默认值：首次启动或未设置时使用'),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.light,
                  title: Text('浅色'),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.dark,
                  title: Text('深色'),
                ),
              ],
            ),
          ),
          const Divider(),
          const _SectionTitle('存储说明'),
          const ListTile(
            leading: Icon(Icons.tune),
            title: Text('主题偏好'),
            subtitle: Text('shared_preferences · 键 ${PrefsService.kThemeModeKey}'),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Text(
              '选择后立即生效并写入本地，关掉应用重新打开仍保持。\n'
              '读取时机：main() 里 await 加载完成后再 runApp，'
              '避免在 build 里同步取值拿到 null。',
              style: TextStyle(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  void _onChanged(ThemeMode? mode) {
    if (mode == null) return;
    onThemeModeChanged(mode);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
