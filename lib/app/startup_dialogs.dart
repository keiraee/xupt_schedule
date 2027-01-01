import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/changelog.dart';
import '../core/constants.dart';
import '../modules/about/update_service.dart';
import 'theme.dart';

bool _sessionExpiredDialogOpen = false;
bool _fetchFailedDialogOpen = false;

/// 会话失效弹窗：保留本地缓存，由用户决定是否重新登录。
Future<void> showSessionExpiredDialog(
  BuildContext? context, {
  required Future<void> Function() onRelogin,
}) async {
  if (context == null || !context.mounted || _sessionExpiredDialogOpen) return;
  _sessionExpiredDialogOpen = true;
  try {
    final relogin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            '登录状态已失效',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          content: const Text(
            '暂无法从学校获取最新数据。\n\n如果课表、考场或成绩可能有变动，请点击「重新登录」同步最新信息；如果没有变动，点击「取消」即可继续查看本地数据。',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.ink,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: AppTheme.dialogActionStyle,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('重新登录'),
            ),
          ],
        );
      },
    );
    if (relogin == true) {
      await onRelogin();
    }
  } finally {
    _sessionExpiredDialogOpen = false;
  }
}

/// 网络或服务端异常弹窗：不误导用户重登，提供取消或重试。
Future<void> showFetchFailedDialog(
  BuildContext? context, {
  required String message,
  required VoidCallback onRetry,
}) async {
  if (context == null || !context.mounted || _fetchFailedDialogOpen) return;
  _fetchFailedDialogOpen = true;
  try {
    final retry = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            '拉取数据失败',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          content: Text(
            '$message\n\n本地缓存仍可正常查看。',
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.ink,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: AppTheme.dialogActionStyle,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('重试'),
            ),
          ],
        );
      },
    );
    if (retry == true) {
      onRetry();
    }
  } finally {
    _fetchFailedDialogOpen = false;
  }
}

/// 更新到新版本后首次进入弹出更新说明（新功能置顶，Bug 修复在后），每个版本仅弹一次。
Future<void> showChangelogIfNeeded(BuildContext? context) async {
  if (context == null || !context.mounted) return;
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;

  final lastSeen = prefs.getString(AppConstants.prefsLastSeenVersion);
  if (lastSeen == AppConstants.appVersion) return;

  final notes = AppChangelog.forVersion(AppConstants.appVersion);
  if (notes == null || notes.isEmpty) {
    await prefs.setString(
      AppConstants.prefsLastSeenVersion,
      AppConstants.appVersion,
    );
    return;
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Text(
              '更新说明',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.ink,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'v${notes.version}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (notes.features.isNotEmpty) ...[
                  const _SectionTitle(
                    icon: Icons.auto_awesome_outlined,
                    label: '新功能',
                    color: AppTheme.ink,
                  ),
                  const SizedBox(height: 6),
                  for (final item in notes.features)
                    _BulletItem(text: item, dotColor: AppTheme.ink),
                ],
                if (notes.features.isNotEmpty && notes.fixes.isNotEmpty)
                  const SizedBox(height: 14),
                if (notes.fixes.isNotEmpty) ...[
                  const _SectionTitle(
                    icon: Icons.build_outlined,
                    label: 'Bug 修复',
                    color: AppTheme.muted,
                  ),
                  const SizedBox(height: 6),
                  for (final item in notes.fixes)
                    _BulletItem(text: item, dotColor: AppTheme.faint),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            style: AppTheme.dialogActionStyle,
            onPressed: () async {
              await prefs.setString(
                AppConstants.prefsLastSeenVersion,
                AppConstants.appVersion,
              );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('我知道了'),
          ),
        ],
      );
    },
  );
}

/// 启动时静默检查更新；仅发现新版本时弹窗询问是否更新。
Future<void> checkAndShowUpdateDialog(BuildContext? context) async {
  if (context == null || !context.mounted) return;
  final result = await UpdateService().check();
  if (!context.mounted || result.isError || !result.hasUpdate) return;

  final url = result.downloadUrl.isNotEmpty
      ? result.downloadUrl
      : '${AppConstants.repoUrl}/releases/latest';

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          '发现新版本 v${result.latestVersion}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前版本 v${AppConstants.appVersion}，是否前往下载更新？',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.ink,
                    height: 1.45,
                  ),
                ),
                if (result.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    result.notes,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.muted,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('暂不'),
          ),
          FilledButton.icon(
            style: AppTheme.dialogActionStyle,
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              final uri = Uri.parse(url);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            icon: const Icon(Icons.download, size: 17),
            label: const Text('立即更新'),
          ),
        ],
      );
    },
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _BulletItem extends StatelessWidget {
  const _BulletItem({required this.text, required this.dotColor});

  final String text;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6.5, right: 7),
            child: Container(
              width: 4.5,
              height: 4.5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.ink,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
