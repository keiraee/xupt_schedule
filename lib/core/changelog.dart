class ReleaseNotes {
  const ReleaseNotes({
    required this.version,
    this.features = const [],
    this.fixes = const [],
  });

  final String version;
  final List<String> features;
  final List<String> fixes;

  bool get isEmpty => features.isEmpty && fixes.isEmpty;
}

class AppChangelog {
  AppChangelog._();

  /// 各版本更新说明（新版本放最前面；每条先展示新功能，再展示 Bug 修复）。
  static const entries = <ReleaseNotes>[
    ReleaseNotes(
      version: '1.2.0',
      features: [
        '接入学生考场查询：在课表与今日页标出考试周徽章、红点与「考」卡片',
        '支持 7 天紧凑课表（含周六、周日），按屏幕高度等比例缩放一屏看全',
        '新增「显示周末」智能开关（有周末课默认开启，支持手动切换）',
        '课表页「今天」右侧新增刷新按钮，可随时重新同步课表与考场',
        '新增版本更新说明弹窗与启动自动检测更新',
      ],
      fixes: [
        '修复会话过期返回 302 跳转登录页时误报「页面无课表数据」',
        '修复今日页右上角周次跟随课表页翻周变化',
        '修复今日页周末有课时头部仍显示「今天是周末」',
        '修复关闭「显示周末」后周末考试不可见',
        '修复跳周列表未纳入超出第 20 周考试周次',
        '修复今日页在后台跨零点后不自动刷新',
        '修复当天课程卡片（isToday）描边缺圆角',
        '修复拉取课表重试时重建 HttpClient 丢失配置',
        '修复课表解析器在非标准格式与多时间行下的漏课问题',
        '补全 2026-2027（一）已知开学日期，移除冗余状态小字',
      ],
    ),
  ];

  static ReleaseNotes? forVersion(String version) {
    final normalized = version.replaceFirst(RegExp(r'^v'), '').trim();
    for (final item in entries) {
      if (item.version == normalized) return item;
    }
    return null;
  }
}
