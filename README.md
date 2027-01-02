# 西邮课表 · Android 客户端

专为西安邮电大学研究生打造的极简课表 Android 客户端（Flutter / GetX）。**App 直连学校统一认证与教务系统**，无需第三方后端，本地 SQLite 离线缓存。

- **项目主页**：<https://keiraee.github.io/xupt_schedule/>
- **下载安装**：[GitHub Releases](https://github.com/keiraee/xupt_schedule/releases/latest)（推荐 `arm64-v8a`）
- **更新日志**：[CHANGELOG.md](CHANGELOG.md)

## 主要特性

- **四 Tab 清晰布局**：今日 / 课表 / 成绩 / 关于（`IndexedStack` 保活滚动位置）
- **7 天一屏自适应课表**：支持周一至周五 / 含周末 7 天紧凑模式（自动检测周末有课并默认开启）、左右滑切周（限定学期周次范围）、单行周导航、实时红色时间线、下拉刷新
- **考场与倒计时**：自动解析考场查询，标出考试周徽章、红点与「考」卡片；今日页直达最近考试倒计时与明日预告
- **成绩与学分看板**：同步加权平均分、已修/应修学分进度、开题状态，支持学位课 / 选修课筛选与未评教提醒
- **应用内更新**：弹窗分段展示「新功能 / Bug 修复」、支持勾选「今日不再提示」、流式下载进度条与取消、按设备 ABI 自动选包、原生 `FileProvider` 拉起安装
- **安全与体验**：RSA 加密登录 + 短信二次认证（MFA）+ SSO Cookie 静默续期（零密码存储）；全局霞鹜文楷（`LXGW WenKai v1.530`）双字重子集字体 + 等宽数字

## 本地运行

```powershell
flutter pub get
flutter run
```

构建分架构精简 Release 包（JDK 17）：

```powershell
flutter build apk --release --split-per-abi --split-debug-info=build/debug-info
```

## 目录结构

```text
lib/
  main.dart
  app/                  # 主题（霞鹜文楷）、公共组件、更新/失效弹窗
  core/                 # 常量、更新日志、日期与节次工具
  data/school/          # 直连学校：SSO 登录、HTML 解析、SQLite 缓存
  modules/
    auth/               # 登录 + 二次验证
    shell/              # 底部四 Tab 导航壳
    today/              # 今日课表、倒计时与明日预告
    schedule/           # 周课表网格与卡片
    grades/             # 成绩与学分看板
    about/              # 学期/周末设置、应用内更新服务
site/                   # 纯静态官网源码（GitHub Pages 自动部署）
tool/                   # build_site.sh / render_site.mjs 预渲染脚本
```

## 说明

- 密码仅用于本次登录请求，不落盘存储
- Cookie 会话仅保存在本机 `shared_preferences`
- 字体鸣谢：[霞鹜文楷 LXGW WenKai](https://github.com/lxgw/LxgwWenKai)（SIL OFL 1.1）
- 仅供校内学习与查课方便使用
