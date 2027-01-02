import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../core/constants.dart';

class UpdateAsset {
  const UpdateAsset({
    required this.name,
    required this.url,
    this.size = 0,
  });

  final String name;
  final String url;
  final int size;
}

class ParsedReleaseNotes {
  const ParsedReleaseNotes({
    this.features = const [],
    this.fixes = const [],
    this.others = const [],
  });

  final List<String> features;
  final List<String> fixes;
  final List<String> others;

  bool get hasSections => features.isNotEmpty || fixes.isNotEmpty;
  bool get isEmpty => features.isEmpty && fixes.isEmpty && others.isEmpty;
}

class UpdateResult {
  const UpdateResult({
    required this.hasUpdate,
    required this.latestVersion,
    this.downloadUrl = '',
    this.apkSize = 0,
    this.notes = '',
    this.error = '',
  });

  final bool hasUpdate;
  final String latestVersion;
  final String downloadUrl;
  final int apkSize;
  final String notes;
  final String error;

  bool get isError => error.isNotEmpty;

  ParsedReleaseNotes get parsedNotes => UpdateService.parseReleaseNotes(notes);
}

class UpdateCancelToken {
  bool _cancelled = false;
  HttpClient? _client;

  bool get isCancelled => _cancelled;

  void attach(HttpClient client) {
    _client = client;
    if (_cancelled) {
      client.close(force: true);
    }
  }

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }
}

class UpdateService {
  static const _channel = MethodChannel('edu.xupt.xupt_schedule_app/updater');
  static const _mockUpdate = bool.fromEnvironment('MOCK_UPDATE');
  static const _mockUpdateUrl = String.fromEnvironment(
    'MOCK_UPDATE_URL',
    defaultValue: 'http://127.0.0.1:8765/xupt_schedule_9.9.9-arm64-v8a.apk',
  );

  /// 解析 GitHub Release 正文为「新功能 / Bug 修复 / 其他」列表。
  static ParsedReleaseNotes parseReleaseNotes(String raw) {
    final features = <String>[];
    final fixes = <String>[];
    final others = <String>[];

    var section = 'other'; // 'feature' | 'fix' | 'other'
    for (final rawLine in raw.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#')) {
        final heading = line.replaceFirst(RegExp(r'^#+\s*'), '').toLowerCase();
        if (heading.contains('新功能') ||
            heading.contains('新增') ||
            heading.contains('feature')) {
          section = 'feature';
        } else if (heading.contains('修复') ||
            heading.contains('bug') ||
            heading.contains('fix')) {
          section = 'fix';
        } else {
          section = 'other';
        }
        continue;
      }

      final cleaned = line
          .replaceFirst(RegExp(r'^[-*•]\s+'), '')
          .replaceAll('**', '')
          .trim();
      if (cleaned.isEmpty) continue;

      switch (section) {
        case 'feature':
          features.add(cleaned);
        case 'fix':
          fixes.add(cleaned);
        default:
          others.add(cleaned);
      }
    }

    return ParsedReleaseNotes(
      features: features,
      fixes: fixes,
      others: others,
    );
  }

  /// 按设备 ABI 优先选择最匹配的分架构 APK；无匹配时退回首个 APK。
  static UpdateAsset? selectBestApkAsset(
    List<UpdateAsset> assets,
    List<String> deviceAbis,
  ) {
    final apks =
        assets.where((a) => a.name.toLowerCase().endsWith('.apk')).toList();
    if (apks.isEmpty) return null;

    for (final abi in deviceAbis) {
      final lower = abi.toLowerCase();
      for (final asset in apks) {
        if (asset.name.toLowerCase().contains(lower)) {
          return asset;
        }
      }
    }
    return apks.first;
  }

  Future<List<String>> _getDeviceAbis() async {
    try {
      final list = await _channel.invokeListMethod<String>('getAbis');
      return list ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<String> _getCacheDir() async {
    final dir = await _channel.invokeMethod<String>('getCacheDir');
    if (dir == null || dir.isEmpty) {
      throw const FileSystemException('无法获取应用缓存目录');
    }
    return dir;
  }

  Future<bool> canInstallPackages() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> openInstallSettings() async {
    await _channel.invokeMethod<bool>('openInstallSettings');
  }

  Future<void> installApk(String path) async {
    await _channel.invokeMethod<bool>('installApk', {'path': path});
  }

  Future<UpdateResult> check() async {
    if (_mockUpdate) {
      return const UpdateResult(
        hasUpdate: true,
        latestVersion: '9.9.9',
        downloadUrl: _mockUpdateUrl,
        apkSize: 0,
        notes: '''### 新功能
- 支持应用内实时下载进度与取消
- 支持按设备架构自动匹配安装包
- 支持勾选「今日不再提示」

### Bug 修复
- 修复更新弹窗需要跳浏览器下载的问题
- 修复弹窗主按钮竖排与转圈未停止''',
      );
    }
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      try {
        final request =
            await client.getUrl(Uri.parse(AppConstants.releasesApi));
        request.headers.set('Accept', 'application/vnd.github+json');
        final response =
            await request.close().timeout(const Duration(seconds: 15));
        final bytes =
            await response.fold<List<int>>([], (p, c) => p..addAll(c));
        final body = utf8.decode(bytes, allowMalformed: true);

        if (response.statusCode != 200) {
          return UpdateResult(
            hasUpdate: false,
            latestVersion: '',
            error: '服务器返回 ${response.statusCode}',
          );
        }

        final json = jsonDecode(body);
        if (json is! Map) {
          return const UpdateResult(
            hasUpdate: false,
            latestVersion: '',
            error: '响应格式异常',
          );
        }

        final tag = (json['tag_name'] ?? '').toString().replaceFirst('v', '');
        final notes = (json['body'] ?? '').toString().trim();
        final rawAssets = (json['assets'] as List?) ?? const [];
        final assets = <UpdateAsset>[];
        for (final asset in rawAssets) {
          if (asset is Map) {
            final name = (asset['name'] ?? '').toString();
            final url = (asset['browser_download_url'] ?? '').toString();
            final size = (asset['size'] as num?)?.toInt() ?? 0;
            if (name.isNotEmpty && url.isNotEmpty) {
              assets.add(UpdateAsset(name: name, url: url, size: size));
            }
          }
        }

        final abis = await _getDeviceAbis();
        final best = selectBestApkAsset(assets, abis);

        final current = _normalizeVersion(AppConstants.appVersion);
        final latest = _normalizeVersion(tag);
        final hasUpdate = _isNewer(latest, current);

        return UpdateResult(
          hasUpdate: hasUpdate,
          latestVersion: tag,
          downloadUrl: best?.url ?? '',
          apkSize: best?.size ?? 0,
          notes: notes,
        );
      } finally {
        client.close(force: true);
      }
    } on SocketException {
      return const UpdateResult(
        hasUpdate: false,
        latestVersion: '',
        error: '网络连接失败，请检查网络后重试',
      );
    } on HttpException {
      return const UpdateResult(
        hasUpdate: false,
        latestVersion: '',
        error: '网络请求异常',
      );
    } catch (e) {
      return UpdateResult(
        hasUpdate: false,
        latestVersion: '',
        error: '$e',
      );
    }
  }

  /// 为 GitHub Release APK 链接前置国内加速代理，避免重复包裹或影响本地调试地址。
  static String applyDownloadProxy(
    String rawUrl, {
    String proxyPrefix = AppConstants.ghProxyPrefix,
  }) {
    final trimmed = proxyPrefix.trim();
    if (trimmed.isEmpty) return rawUrl;
    if (!rawUrl.startsWith('https://github.com/')) return rawUrl;
    final prefix = trimmed.endsWith('/') ? trimmed : '$trimmed/';
    return '$prefix$rawUrl';
  }

  /// 应用内流式下载 APK：优先走 gh-proxy 加速，异常时自动回退 GitHub 直连。
  Future<String> downloadApk({
    required String url,
    required String version,
    int expectedSize = 0,
    required void Function(int received, int total) onProgress,
    UpdateCancelToken? cancelToken,
  }) async {
    final proxied = applyDownloadProxy(url);
    final candidates = proxied != url ? <String>[proxied, url] : <String>[url];

    Object? lastError;
    for (final candidate in candidates) {
      try {
        return await _downloadFromUrl(
          url: candidate,
          version: version,
          expectedSize: expectedSize,
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      } on UpdateCancelledException {
        rethrow;
      } catch (e) {
        if (cancelToken?.isCancelled == true) {
          throw const UpdateCancelledException();
        }
        lastError = e;
      }
    }
    throw lastError!;
  }

  Future<String> _downloadFromUrl({
    required String url,
    required String version,
    int expectedSize = 0,
    required void Function(int received, int total) onProgress,
    UpdateCancelToken? cancelToken,
  }) async {
    final cacheRoot = await _getCacheDir();
    final updatesDir = Directory('$cacheRoot/updates');
    if (!updatesDir.existsSync()) {
      updatesDir.createSync(recursive: true);
    } else {
      // 清理旧的残留安装包，避免占用缓存空间
      for (final entity in updatesDir.listSync()) {
        if (entity is File) {
          try {
            entity.deleteSync();
          } catch (_) {}
        }
      }
    }

    final safeVer = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final partFile = File('${updatesDir.path}/xupt_schedule_$safeVer.apk.part');
    final targetFile = File('${updatesDir.path}/xupt_schedule_$safeVer.apk');

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    cancelToken?.attach(client);
    IOSink? sink;

    try {
      final request = await client.getUrl(Uri.parse(url));
      request.followRedirects = true;
      request.maxRedirects = 8;
      final response =
          await request.close().timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw HttpException('下载失败，服务器返回 ${response.statusCode}');
      }

      final total = response.contentLength > 0
          ? response.contentLength
          : expectedSize;
      var received = 0;
      sink = partFile.openWrite();

      await for (final chunk in response) {
        if (cancelToken?.isCancelled == true) {
          throw const UpdateCancelledException();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (total > 0 && received < total) {
        throw const HttpException('安装包下载不完整，请重试');
      }

      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      await partFile.rename(targetFile.path);
      return targetFile.path;
    } on UpdateCancelledException {
      await _safeCleanup(sink, partFile);
      rethrow;
    } on SocketException {
      await _safeCleanup(sink, partFile);
      throw const SocketException('网络连接失败，请检查网络后重试');
    } catch (_) {
      await _safeCleanup(sink, partFile);
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _safeCleanup(IOSink? sink, File partFile) async {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (partFile.existsSync()) partFile.deleteSync();
    } catch (_) {}
  }

  List<int> _normalizeVersion(String version) {
    final cleaned = version.replaceFirst(RegExp(r'\+.*$'), '');
    return cleaned.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  bool _isNewer(List<int> latest, List<int> current) {
    final len = latest.length > current.length ? latest.length : current.length;
    for (var i = 0; i < len; i++) {
      final l = i < latest.length ? latest[i] : 0;
      final c = i < current.length ? current[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }
}

class UpdateCancelledException implements Exception {
  const UpdateCancelledException();

  @override
  String toString() => '下载已取消';
}
