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
      version: '1.3.0',
      features: [
        '新增「成绩」查询页面（加权均分、学分进度、开题状态、学位/选修筛选与未评教提醒），底部导航升级为四 Tab',
        '全局接入霞鹜文楷（LXGW WenKai v1.530）双字重子集字体（GB2312 全量 6,763 字 + 项目字符），补齐等宽数字与系统字体回退',
        '新增应用内更新：结构化展示更新说明、支持「今日不再提示」、流式下载进度条与取消、按 ABI 自动选包、原生 FileProvider 安装与授权引导',
        '今日页新增「最近考试倒计时」卡片（点击直跳考试周）、「明日预告」与「进行中 / N 分钟后」状态高亮',
        '课表页新增实时红色时间指示线、左右滑动切周（限定学期第 1~maxWeek 周），三页统一支持下拉刷新并精简右上角冗余刷新按钮',
        '课表顶栏合并为单行省出约 46dp 高度，网格精简尾部课程类型标签（详情弹窗保留全称）',
        '新增 SSO Cookie 静默续期会话机制（零密码存储），拉取失败/失效改为弹窗提醒保留本地数据',
        'Tab 改用 IndexedStack 保活滚动位置并增加轻震动反馈；关于页将「退出登录」移至上方，页脚低调显示作者、字体与上次同步时间',
        '启用分架构打包、jniLibs 压缩与 R8 代码/资源裁剪，大幅优化安装包体积',
      ],
      fixes: [
        '修复首次进入成绩页遇会话过期时直接踢回登录页的问题',
        '修复拉取课表或成绩失败/失效时直接跳登录页中断离线查看的问题',
        '修复全部弹窗主按钮被拉满宽导致按钮竖排的问题',
        '修复同步失败弹窗期间刷新图标仍在后台持续转圈的问题',
        '修复考试卡片时间截断与长课程名显示不全的问题',
        '修复切换学期失败后 termCode 未正确回退的问题',
        '修复 WeekTimetable 按天重复过滤排序与无关重绘问题',
      ],
    ),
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
