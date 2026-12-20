import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:local_store/main.dart';
import 'package:local_store/services/prefs_service.dart';

void main() {
  test('未设置时解析为跟随系统', () {
    expect(PrefsService.parseThemeMode(null), ThemeMode.system);
    expect(PrefsService.parseThemeMode('foo'), ThemeMode.system);
    expect(PrefsService.parseThemeMode('dark'), ThemeMode.dark);
  });

  testWidgets('切换深色后界面立即变化并写入偏好', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const LocalStoreApp(initialThemeMode: ThemeMode.light));

    expect(find.text('设置'), findsOneWidget);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    final sp = await SharedPreferences.getInstance();
    expect(sp.getString(PrefsService.kThemeModeKey), 'dark');
  });
}
