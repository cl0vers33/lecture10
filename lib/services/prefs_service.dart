import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// shared_preferences 封装：只负责"少量配置"类数据（本项目为主题偏好）。
///
/// 选型说明（三问）：
///   1. 数据是"整体一份"还是"很多条"？—— 一个键值，整体一份；
///   2. 要不要按条件查？—— 不要，按键直取；
///   3. 是否敏感？—— 否。
/// 结论：落在 shared_preferences 这一格。
class PrefsService {
  PrefsService._();

  /// 主题键。值域固定为 system / light / dark 三个字符串。
  static const String kThemeModeKey = 'themeMode';

  static const Set<String> _allowed = {'system', 'light', 'dark'};

  /// 读取主题偏好。
  ///
  /// 首次启动（键不存在）或存了非法值时一律兜底成 ThemeMode.system，
  /// 避免 ?? 之后仍拿到 null 导致 UI 空白。
  static Future<ThemeMode> loadThemeMode() async {
    final sp = await SharedPreferences.getInstance();
    return parseThemeMode(sp.getString(kThemeModeKey));
  }

  /// 写入主题偏好。`setString` 返回 `Future<bool>`，必须 await 才确保写盘完成。
  static Future<bool> saveThemeMode(ThemeMode mode) async {
    final sp = await SharedPreferences.getInstance();
    return sp.setString(kThemeModeKey, mode.name);
  }

  /// 字符串 -> ThemeMode。单独抽出来是为了可测试、可复用。
  static ThemeMode parseThemeMode(String? raw) {
    if (raw == null || !_allowed.contains(raw)) return ThemeMode.system;
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
