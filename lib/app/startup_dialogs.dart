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

/// 启动时静默检查更新；若今日未勾选「今日不再提示」且发现新版本，则弹出应用内更新弹窗。
Future<void> checkAndShowUpdateDialog(BuildContext? context) async {
  if (context == null || !context.mounted) return;
  final prefs = await SharedPreferences.getInstance();
  final dismissedDate = prefs.getString(AppConstants.prefsUpdateDismissDate);
  if (dismissedDate == _todayKey()) return;

  final result = await UpdateService().check();
  if (!context.mounted || result.isError || !result.hasUpdate) return;

  await showUpdateDialog(
    context,
    result: result,
    allowSkipToday: true,
  );
}

String _todayKey() {
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}

/// 展示版本更新弹窗：新功能 + Bug 修复、「今日不再提示」勾选、应用内下载进度与自动拉起安装。
Future<void> showUpdateDialog(
  BuildContext? context, {
  required UpdateResult result,
  bool allowSkipToday = false,
  UpdateService? service,
}) async {
  if (context == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _InAppUpdateDialog(
      result: result,
      allowSkipToday: allowSkipToday,
      service: service ?? UpdateService(),
    ),
  );
}

enum _UpdatePhase { prompt, downloading, needPermission, ready, error }

class _InAppUpdateDialog extends StatefulWidget {
  const _InAppUpdateDialog({
    required this.result,
    required this.allowSkipToday,
    required this.service,
  });

  final UpdateResult result;
  final bool allowSkipToday;
  final UpdateService service;

  @override
  State<_InAppUpdateDialog> createState() => _InAppUpdateDialogState();
}

class _InAppUpdateDialogState extends State<_InAppUpdateDialog> {
  _UpdatePhase _phase = _UpdatePhase.prompt;
  bool _skipToday = false;
  int _received = 0;
  int _total = 0;
  String _errorMsg = '';
  String? _apkPath;
  UpdateCancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  String get _fallbackUrl => widget.result.downloadUrl.isNotEmpty
      ? widget.result.downloadUrl
      : '${AppConstants.repoUrl}/releases/latest';

  Future<void> _onCancelPrompt() async {
    if (widget.allowSkipToday && _skipToday) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.prefsUpdateDismissDate, _todayKey());
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _startDownload() async {
    final url = widget.result.downloadUrl;
    if (url.isEmpty) {
      await _openBrowserFallback();
      return;
    }

    final token = UpdateCancelToken();
    _cancelToken = token;
    setState(() {
      _phase = _UpdatePhase.downloading;
      _received = 0;
      _total = widget.result.apkSize;
      _errorMsg = '';
    });

    try {
      final path = await widget.service.downloadApk(
        url: url,
        version: widget.result.latestVersion,
        expectedSize: widget.result.apkSize,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            if (total > 0) _total = total;
          });
        },
      );
      if (!mounted) return;
      _apkPath = path;
      await _triggerInstall();
    } on UpdateCancelledException {
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.prompt);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.error;
        _errorMsg = e.toString().replaceFirst(RegExp(r'^[A-Za-z]+Exception:\s*'), '');
      });
    }
  }

  Future<void> _triggerInstall() async {
    final path = _apkPath;
    if (path == null || path.isEmpty) return;
    final allowed = await widget.service.canInstallPackages();
    if (!mounted) return;
    if (!allowed) {
      setState(() => _phase = _UpdatePhase.needPermission);
      return;
    }
    try {
      setState(() => _phase = _UpdatePhase.ready);
      await widget.service.installApk(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.error;
        _errorMsg = '拉起安装器失败：$e';
      });
    }
  }

  Future<void> _openBrowserFallback() async {
    final uri = Uri.parse(_fallbackUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDownloading = _phase == _UpdatePhase.downloading;
    return PopScope(
      canPop: !isDownloading,
      child: AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: _buildTitle(),
        content: _buildContent(),
        actions: _buildActions(),
      ),
    );
  }

  Widget _buildTitle() {
    final title = switch (_phase) {
      _UpdatePhase.downloading => '正在下载 v${widget.result.latestVersion}',
      _UpdatePhase.needPermission => '需要安装权限',
      _UpdatePhase.ready => '下载完成',
      _UpdatePhase.error => '更新失败',
      _UpdatePhase.prompt => '发现新版本',
    };
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
          ),
        ),
        if (_phase == _UpdatePhase.prompt) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.ink,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'v${widget.result.latestVersion}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildContent() {
    switch (_phase) {
      case _UpdatePhase.prompt:
        final parsed = widget.result.parsedNotes;
        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前版本 v${AppConstants.appVersion}'
                  '${widget.result.apkSize > 0 ? ' · 安装包 ${_formatMb(widget.result.apkSize)} MB' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.faint,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 12),
                if (parsed.hasSections) ...[
                  if (parsed.features.isNotEmpty) ...[
                    const _SectionTitle(
                      icon: Icons.auto_awesome_outlined,
                      label: '新功能',
                      color: AppTheme.ink,
                    ),
                    const SizedBox(height: 6),
                    for (final item in parsed.features)
                      _BulletItem(text: item, dotColor: AppTheme.ink),
                  ],
                  if (parsed.features.isNotEmpty && parsed.fixes.isNotEmpty)
                    const SizedBox(height: 12),
                  if (parsed.fixes.isNotEmpty) ...[
                    const _SectionTitle(
                      icon: Icons.build_outlined,
                      label: 'Bug 修复',
                      color: AppTheme.muted,
                    ),
                    const SizedBox(height: 6),
                    for (final item in parsed.fixes)
                      _BulletItem(text: item, dotColor: AppTheme.faint),
                  ],
                ] else if (widget.result.notes.isNotEmpty) ...[
                  Text(
                    widget.result.notes,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.ink,
                      height: 1.45,
                    ),
                  ),
                ] else ...[
                  const Text(
                    '包含功能改进与问题修复，建议升级到最新版本。',
                    style: TextStyle(fontSize: 13, color: AppTheme.ink),
                  ),
                ],
                if (widget.allowSkipToday) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _skipToday = !_skipToday),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _skipToday,
                              activeColor: AppTheme.ink,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (v) =>
                                  setState(() => _skipToday = v ?? false),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            '今日不再提示',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );

      case _UpdatePhase.downloading:
        final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
        final percent =
            progress != null ? '${(progress * 100).toStringAsFixed(0)}%' : '下载中';
        final sizeText = _total > 0
            ? '${_formatMb(_received)} / ${_formatMb(_total)} MB'
            : '${_formatMb(_received)} MB';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppTheme.soft2,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  sizeText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.muted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                Text(
                  percent,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        );

      case _UpdatePhase.needPermission:
        return const Text(
          '安装包已下载完成。请先在系统设置中开启「允许安装未知应用」权限，返回后点击「继续安装」即可。',
          style: TextStyle(fontSize: 13.5, color: AppTheme.ink, height: 1.5),
        );

      case _UpdatePhase.ready:
        return const Text(
          '安装包已准备就绪，请在系统安装界面完成升级。若未自动弹出，可点击「重新安装」。',
          style: TextStyle(fontSize: 13.5, color: AppTheme.ink, height: 1.5),
        );

      case _UpdatePhase.error:
        return Text(
          '$_errorMsg\n\n你可以重试下载，或切换到浏览器手动下载安装。',
          style: const TextStyle(fontSize: 13.5, color: AppTheme.ink, height: 1.5),
        );
    }
  }

  List<Widget> _buildActions() {
    switch (_phase) {
      case _UpdatePhase.prompt:
        return [
          TextButton(
            onPressed: _onCancelPrompt,
            child: const Text('取消'),
          ),
          FilledButton.icon(
            style: AppTheme.dialogActionStyle,
            onPressed: _startDownload,
            icon: const Icon(Icons.download, size: 17),
            label: const Text('立即更新'),
          ),
        ];

      case _UpdatePhase.downloading:
        return [
          TextButton(
            onPressed: () => _cancelToken?.cancel(),
            child: const Text('取消下载'),
          ),
        ];

      case _UpdatePhase.needPermission:
        return [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('稍后'),
          ),
          TextButton(
            onPressed: widget.service.openInstallSettings,
            child: const Text('去开启'),
          ),
          FilledButton(
            style: AppTheme.dialogActionStyle,
            onPressed: _triggerInstall,
            child: const Text('继续安装'),
          ),
        ];

      case _UpdatePhase.ready:
        return [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
          FilledButton(
            style: AppTheme.dialogActionStyle,
            onPressed: _triggerInstall,
            child: const Text('重新安装'),
          ),
        ];

      case _UpdatePhase.error:
        return [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
          TextButton(
            onPressed: _openBrowserFallback,
            child: const Text('浏览器下载'),
          ),
          FilledButton(
            style: AppTheme.dialogActionStyle,
            onPressed: _startDownload,
            child: const Text('重试'),
          ),
        ];
    }
  }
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
