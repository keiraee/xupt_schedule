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
}
