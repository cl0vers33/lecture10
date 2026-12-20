# local_store —— 课堂作业十（本地数据存储）

第 10 课课堂案例 `local_store` 的完整复现 + 自主实践基本要求实现：**主题记忆（shared_preferences）＋ 备忘录（sqflite）＋ 关键词搜索 ＋ 导出 JSON**。

纯 Flutter 官方组件，除存储三件套（`shared_preferences` / `sqflite` / `path_provider`）外无其他第三方依赖。

## 运行

```bash
cd local_store
flutter pub get

flutter run -d windows     # Windows 桌面（本作业的验证环境）
flutter run -d <安卓设备>   # 手机端
flutter test               # 7 个测试：主题解析、CRUD、搜索、导出、主题切换
dart analyze               # 0 issue
```

> **平台说明**：`sqflite` 只提供 Android/iOS/macOS 实现，桌面端需切到 FFI 工厂。`lib/services/notes_repository.dart` 的 `_open()` 里做了 `sqfliteFfiInit()` + `databaseFactory = databaseFactoryFfi` 的适配（仅 Windows/Linux 生效），数据库文件放在 `getApplicationSupportDirectory()` 下；Android 端仍走原生 `getDatabasesPath()`。两边 SQL 与 API 完全一致。
>
> Windows 首次构建若提示 `Building with plugins requires symlink support`，在「设置 → 系统 → 开发者选项」打开「开发人员模式」即可。

## 目录结构

```
lib/
├── main.dart                     # 读取主题 -> runApp（读取时机是关键）
├── models/
│   └── note.dart                 # 备忘录模型（行 <-> 对象）
├── pages/
│   ├── home_shell.dart           # 底部导航：备忘录 / 设置
│   ├── notes_page.dart           # 列表 + 搜索 + 导出 + 增删改置顶
│   ├── note_edit_page.dart       # 新增/编辑表单（复用第 8 课校验）
│   └── settings_page.dart        # 主题三选（跟随系统/浅色/深色）
└── services/
    ├── prefs_service.dart        # shared_preferences 封装（默认值兜底）
    ├── notes_repository.dart     # sqflite 建库建表 + CRUD + 条件查询
    └── notes_export_service.dart # 导出 JSON 到应用文档目录
```

## 任务对照

| 要求 | 实现位置 | 说明 |
|---|---|---|
| 案例复现 步骤一：主题记忆 | `settings_page.dart` + `prefs_service.dart` + `main.dart` | 三选主题写入 `shared_preferences`，`main()` 里 `await` 读取后作为初始值，重启保持 |
| 案例复现 步骤二：备忘录 CRUD | `notes_repository.dart` + `notes_page.dart` + `note_edit_page.dart` | 建 `notes` 表；新增（表单校验）、列表（`ListView.builder`，置顶优先）、编辑、删除四操作齐全 |
| 案例复现 步骤三：搜索与导出 | `notes_page.dart` 搜索框 + `notes_export_service.dart` | `where: "title LIKE ? OR body LIKE ?"` 参数化查询；导出按钮把全部 notes 写成文档目录下的 `notes_export.json` |
| 自主实践 1：重启保持 + 默认值兜底 | `prefs_service.dart` | `getString` 为 `null` 或非法值时兜底 `ThemeMode.system`；写入 `await setString` |
| 自主实践 2：四操作 + 置顶/排序 | `notes_repository.dart` | `orderBy: 'pinned DESC, updatedAt DESC'`；置顶/取消置顶直接改 `pinned` 列 |
| 自主实践 3：搜索 + 空结果提示 | `notes_page.dart` 的 `_MessageState` | 区分「还没有备忘录」与「没有匹配的备忘录」，后者给「清除关键词」按钮 |
| 自主实践 4：AI 使用标注 | 本文末节 | 见「AI 使用标注」 |
| 选做 1：版本迁移实验 | 本文「附：迁移实验做法」 | 说明 version 1→2 加列的完整改法（不改变本次提交的 DDL） |
| 选做 2：加密存储思路 | 本文「附：敏感数据方案对比」 | token 会话 / flutter_secure_storage 对比 |

## 关键实现

### 1. 建表 DDL（与指南 5.1 一致）

```dart
const String kNotesDdl =
    'CREATE TABLE notes('
    'id INTEGER PRIMARY KEY AUTOINCREMENT, '
    'title TEXT NOT NULL, '
    'body TEXT, '
    'pinned INT DEFAULT 0, '
    'updatedAt TEXT)';

final db = await openDatabase(path, version: 1, onCreate: (db, v) async {
  await db.execute(kNotesDdl);
});
```

表结构一旦上线就不要直接改：加列必须升 `version` 并在 `onUpgrade` 里 `ALTER TABLE`，否则老用户两边回调都不跑（演示站 EX24「新列失踪」）。

### 2. 一处条件查询（参数化，防注入）

```dart
final rows = await db.query(
  'notes',
  where: 'title LIKE ? OR body LIKE ?',
  whereArgs: ['%$kw%', '%$kw%'],
  orderBy: 'pinned DESC, updatedAt DESC',
);
```

用户输入只进 `whereArgs`，永远拼不进 SQL 字符串。搜索 `' OR '1'='1` 时它只是一段普通文本，命中 0 条（EX23「搜索框注入」的反面）。

### 3. 主题读取的时机

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ThemeMode initialThemeMode = await PrefsService.loadThemeMode(); // 先 await
  runApp(LocalStoreApp(initialThemeMode: initialThemeMode));            // 再渲染
}
```

`SharedPreferences.getInstance()` 是异步的。若在 `build` 里同步取，第一次一定拿到 `null`，`?? ThemeMode.system` 每次兜底成默认值——表现就是「开关打开，重开又白开」（EX21「总不记得我」）。写盘一直是成功的，坏的是读的时机。

### 4. 桌面端 FFI 适配

```dart
if (_isDesktop) {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
```

Android 不执行这段，保持 `sqflite` 默认工厂；两端的 `openDatabase / insert / query / update / delete` 调用完全一致。

## Git 提交记录

```
feat: theme persistence via shared_preferences   # 步骤一：主题记忆
feat: notes crud with sqflite                     # 步骤二：备忘录 CRUD + 表单校验 + 测试
feat: keyword search & json export                # 步骤三：搜索、空结果提示、导出 JSON
docs: README（任务对照/关键代码/检查点/AI 标注）    # 文档
```

## 检查点自测步骤

1. **重启主题保持**：设置页选「深色」→ 关闭应用 → 重新打开，仍是深色；选「跟随系统」则跟随系统深浅色。
2. **默认值兜底**：首次安装（或清数据）后打开，主题为「跟随系统」，不崩溃。
3. **新增**：点「新建」→ 标题留空点保存 → 提示「标题不能为空」且不写入；填标题保存 → 列表出现该条。
4. **置顶优先**：对第 2 条点「置顶」→ 它排到列表第一位，图标变成图钉。
5. **编辑**：点任意一条 → 改标题保存 → 列表即时更新，更新时间刷新。
6. **删除**：菜单选「删除」→ 确认框 → 列表移除并提示。
7. **搜索**：输入 `sqflite` → 只留下标题/正文包含它的记录；输入 `' OR '1'='1` → 「没有匹配的备忘录」（0 条）。
8. **导出**：点右上角导出 → 对话框显示 `notes_export.json` 的绝对路径；打开该文件，内容含 `count` 与全部 `notes`。
9. **持久化**：关掉应用重开，新增的备忘录仍在（sqflite 落盘）。

## 选型说明（三问）

| 数据 | 三问答案 | 结论 |
|---|---|---|
| 主题偏好 | 整体一份键值 / 不用按条件查 / 不敏感 | `shared_preferences` |
| 备忘录 | 很多条结构化记录 / 需按关键词条件查与排序 / 不敏感 | `sqflite` |
| 导出快照 | 整体一份 / 不查 / 不敏感 | 文件（`path_provider` + `dart:io`） |

## 附：迁移实验做法（选做 1）

```dart
// version: 1 -> 2
onCreate: (db, v) async {
  await db.execute(kNotesDdl);          // 新用户直接是带 color 列的新 DDL
  await db.execute('ALTER TABLE notes ADD COLUMN color TEXT');
},
onUpgrade: (db, oldV, newV) async {
  if (oldV < 2) {
    await db.execute('ALTER TABLE notes ADD COLUMN color TEXT'); // 老用户补列，数据不动
  }
},
```

验证方法：先用 v1 建库写入 2 条 → 改 `kDbVersion = 2` 并加上述代码 → 重启，老数据仍在且查询 `color` 不报 `no such column`。

## 附：敏感数据方案对比（选做 2）

| 方案 | 原理 | 适用 | 代价 |
|---|---|---|---|
| 不存密码，只存会话 token | 登录换取短期 token，过期重登 | 账号体系 | 需后端配合 |
| `flutter_secure_storage` | iOS Keychain / Android Keystore / Windows DPAPI 加密 | 必须落盘的密钥、token | 需插件，容量小，非数据库 |
| `shared_preferences` / 文件 / 未加密 SQLite | 明文落盘 | 只放非敏感配置 | 被读即泄漏（EX25「密码裸奔」） |

结论：敏感信息不是「换个姿势存」，而是「根本不这么存」——优先会话 token，其次系统钥匙串加密。

## AI 使用标注

- **使用方式**：用 Trae（AI 编程助手）按《实践指南十》第五章步骤拆解需求、生成代码初稿与测试初稿；三轮提交分别对应指南步骤一/二/三。
- **人工验证**：
  1. `dart analyze`：0 issue；
  2. `flutter test`：7 个测试全部通过（主题解析、CRUD、置顶排序、搜索命中/注入 0 命中/空结果、导出 payload、主题切换写盘）；
  3. 在 Windows 桌面端按「检查点自测步骤」逐条手动操作并截图，确认重启后主题与数据都保持。
- **AI 建议中被修正/确认的地方**：
  - 初版把 `RadioListTile` 的 `groupValue/onChanged` 直接写在按钮上，`dart analyze` 报废弃（Flutter 3.32+ 改为 `RadioGroup` 祖先统一管理），已改为 `RadioGroup<ThemeMode>` 包裹；
  - 主题切换的 widget 测试初版用 `pumpAndSettle()`，因列表加载中的进度圈是无限动画而超时，改为定量 `pump(Duration)`；
  - 桌面端首版直接用 `sqflite` 默认工厂，运行时报工厂未初始化，按 `sqflite_common_ffi` 官方说明改为桌面注入 FFI 工厂。
- **未使用 AI 的部分**：选型三问结论、检查点截图、迁移实验与敏感数据对比的最终结论按本人理解整理。
