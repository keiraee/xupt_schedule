import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xupt_schedule_app/app/startup_dialogs.dart';
import 'package:xupt_schedule_app/core/constants.dart';
import 'package:xupt_schedule_app/modules/about/update_service.dart';

class _FakeUpdateService extends UpdateService {
  final completer = Completer<String>();
  void Function(int received, int total)? lastOnProgress;

  @override
  Future<String> downloadApk({
    required String url,
    required String version,
    int expectedSize = 0,
    required void Function(int received, int total) onProgress,
    UpdateCancelToken? cancelToken,
  }) {
    lastOnProgress = onProgress;
    return completer.future;
  }

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> installApk(String path) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows changelog once with features above fixes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final firstFuture = showChangelogIfNeeded(ctx);
    await tester.pumpAndSettle();

    expect(find.text('更新说明'), findsOneWidget);
    expect(find.text('v${AppConstants.appVersion}'), findsOneWidget);
    final featuresDy = tester.getTopLeft(find.text('新功能')).dy;
    final fixesDy = tester.getTopLeft(find.text('Bug 修复')).dy;
    expect(featuresDy, lessThan(fixesDy));

    await tester.tap(find.text('我知道了'));
    await tester.pumpAndSettle();
    await firstFuture;

    // 第二次进入不再弹窗
    await showChangelogIfNeeded(ctx);
    await tester.pumpAndSettle();
    expect(find.text('更新说明'), findsNothing);
  });

  testWidgets('session expired dialog respects cancel and relogin',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    var reloginCount = 0;
    final cancelFuture = showSessionExpiredDialog(
      ctx,
      onRelogin: () async => reloginCount += 1,
    );
    await tester.pumpAndSettle();
    expect(find.text('登录状态已失效'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await cancelFuture;
    expect(reloginCount, 0);

    final reloginFuture = showSessionExpiredDialog(
      ctx,
      onRelogin: () async => reloginCount += 1,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新登录'));
    await tester.pumpAndSettle();
    await reloginFuture;
    expect(reloginCount, 1);
  });

  testWidgets('fetch failed dialog triggers retry only on confirm',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    var retries = 0;
    final f = showFetchFailedDialog(
      ctx,
      message: '网络连接超时',
      onRetry: () => retries += 1,
    );
    await tester.pumpAndSettle();
    expect(find.text('拉取数据失败'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    await f;
    expect(retries, 1);
  });

  test('parseReleaseNotes splits features and fixes sections', () {
    final parsed = UpdateService.parseReleaseNotes('''
### 新功能
- 接入学生成绩查询
- 新增考前倒计时

### Bug 修复
- 修复弹窗按钮竖排
''');
    expect(parsed.features, ['接入学生成绩查询', '新增考前倒计时']);
    expect(parsed.fixes, ['修复弹窗按钮竖排']);
  });

  test('selectBestApkAsset prefers matching device ABI', () {
    const assets = [
      UpdateAsset(name: 'app-armeabi-v7a.apk', url: 'https://x/v7a.apk'),
      UpdateAsset(name: 'app-arm64-v8a.apk', url: 'https://x/arm64.apk'),
      UpdateAsset(name: 'app-x86_64.apk', url: 'https://x/x64.apk'),
    ];
    expect(
      UpdateService.selectBestApkAsset(assets, ['arm64-v8a', 'armeabi-v7a'])?.url,
      'https://x/arm64.apk',
    );
    expect(
      UpdateService.selectBestApkAsset(assets, ['unknown'])?.url,
      'https://x/v7a.apk',
    );
  });

  test('applyDownloadProxy wraps GitHub URLs and skips non-GitHub URLs', () {
    const raw =
        'https://github.com/keiraee/xupt_schedule/releases/download/v1.3.0/app-arm64-v8a.apk';
    expect(
      UpdateService.applyDownloadProxy(raw),
      'https://gh.keiraee.top/$raw',
    );
    expect(
      UpdateService.applyDownloadProxy('http://127.0.0.1:8765/test.apk'),
      'http://127.0.0.1:8765/test.apk',
    );
    expect(
      UpdateService.applyDownloadProxy(raw, proxyPrefix: ''),
      raw,
    );
  });

  testWidgets('update dialog persists skip-today and shows in-app progress',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    const result = UpdateResult(
      hasUpdate: true,
      latestVersion: '1.3.0',
      downloadUrl: 'https://example.com/app-arm64-v8a.apk',
      apkSize: 10 * 1024 * 1024,
      notes: '### 新功能\n- 应用内更新进度\n### Bug 修复\n- 修复弹窗布局',
    );

    // 1. 勾选「今日不再提示」并点击「取消」
    final skipFuture = showUpdateDialog(
      ctx,
      result: result,
      allowSkipToday: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('v1.3.0'), findsOneWidget);
    expect(find.text('新功能'), findsOneWidget);
    expect(find.text('Bug 修复'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('新功能')).dy,
      lessThan(tester.getTopLeft(find.text('Bug 修复')).dy),
    );

    await tester.tap(find.text('今日不再提示'));
    await tester.pump();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await skipFuture;

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConstants.prefsUpdateDismissDate), isNotNull);

    // 2. 点击「立即更新」切换到应用内下载进度视图
    final fake = _FakeUpdateService();
    final dlFuture = showUpdateDialog(
      ctx,
      result: result,
      allowSkipToday: false,
      service: fake,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('立即更新'));
    await tester.pump();

    expect(find.text('正在下载 v1.3.0'), findsOneWidget);
    fake.lastOnProgress?.call(5 * 1024 * 1024, 10 * 1024 * 1024);
    await tester.pump();
    expect(find.text('5.0 / 10.0 MB'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);

    await tester.tap(find.text('取消下载'));
    fake.completer.completeError(const UpdateCancelledException());
    await tester.pumpAndSettle();
    expect(find.text('发现新版本'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await dlFuture;
  });
}
