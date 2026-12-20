import 'package:flutter/material.dart';

import 'pages/settings_page.dart';
import 'services/prefs_service.dart';

/// 步骤一：主题记忆。
///
/// 读取时机是关键——getInstance() 是异步的，必须在 runApp 之前 await 完成，
/// 把结果作为初始值传进根部 State，之后切换再 setState + 异步落盘。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ThemeMode initialThemeMode = await PrefsService.loadThemeMode();
  runApp(LocalStoreApp(initialThemeMode: initialThemeMode));
}

class LocalStoreApp extends StatefulWidget {
  const LocalStoreApp({super.key, required this.initialThemeMode});

  final ThemeMode initialThemeMode;

  @override
  State<LocalStoreApp> createState() => _LocalStoreAppState();
}

class _LocalStoreAppState extends State<LocalStoreApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;

  void _changeThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    setState(() => _themeMode = mode);
    // 先更新界面再落盘：写盘是异步的，失败也不该卡住交互。
    PrefsService.saveThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    const Color seed = Color(0xFF6750A4);
    return MaterialApp(
      title: 'local_store',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: _themeMode,
      home: SettingsPage(
        themeMode: _themeMode,
        onThemeModeChanged: _changeThemeMode,
      ),
    );
  }
}
