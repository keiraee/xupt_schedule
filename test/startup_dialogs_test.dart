import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xupt_schedule_app/app/startup_dialogs.dart';
import 'package:xupt_schedule_app/core/constants.dart';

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
}
