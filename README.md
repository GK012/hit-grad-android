# 工大研助手 · Android 交互原型（FlClash / prism_ui）

这个工程是为了验证「把 FlClash 的液态玻璃与全套交互设计搬到工大研助手」而建的 Android 原型。

## 下载安装

- **APK 直链（GitHub Release）**：[HIT_Grad_Android-1.0.0-prototype.apk](https://github.com/GK012/hit-grad-android/releases/download/v1.0.0-prototype/HIT_Grad_Android-1.0.0-prototype.apk)
- **Release 页面**：<https://github.com/GK012/hit-grad-android/releases/tag/v1.0.0-prototype>
- **手机安装**：在 Android 手机浏览器打开上面的 Release 页面 → 展开 Assets → 点击 `HIT_Grad_Android-1.0.0-prototype.apk` 下载 → 允许「安装未知来源应用」后安装。安装包包含 `arm64-v8a / armeabi-v7a / x86_64`，适用于 Android 7.0+ 真机（建议骁龙 8 系及以上 GPU，液态玻璃效果更顺滑）。
- **电脑 adb**：
  ```bash
  adb install -r HIT_Grad_Android-1.0.0-prototype.apk
  ```
- 源码：<https://github.com/GK012/hit-grad-android>

## 它直接用了 FlClash 的什么

界面与交互没有自己重写，直接引入 FlClash 的 UI 库 [`prism_ui`](https://github.com/chen08209/prism_ui)（v0.1.3，GPL-3.0），以及 FlClash 的图标字形集：

- **真实液态玻璃**：`LiquidGlassHost` 捕获背景绘制到图集 → `shaders/liquid_glass.frag` FragmentShader 做超椭圆曲面折射、边缘色散、镜面高光、色散暗边、Vibrancy 饱和度增强。
- **果冻悬浮底栏**：`NavigationDock` —— 选中项 lens 放大、按下上浮、左右拖拽跟手、rubber-band 越界、速度/加速度驱动的果冻拉伸、触摸光晕、轻震动反馈。
- **弹性按压与墨水粒子**：`PressSurface` / `ElasticPress` —— 150ms 延迟按压高亮、松手回弹、ink sparkle shader 粒子；卡片可拖拽越界回弹。
- **丝滑转场**：`showSheet` / `showSnapSheet`（UIKit 质量-刚度 1000/3 临界阻尼弹簧、多档停靠、甩动提交）、`showFloatingDialog`（液态玻璃弹窗）、`BannerHost`（玻璃横幅）、`SegmentedControl` 弹簧滑块、`Switch` 弹簧按压。
- **质感系统**：`seededColorScheme` 的 4 种色彩风格（鲜明 / 淡彩 / 柔和 / 极简），纯色白天/夜间模式、超椭圆圆角、自动排版与弹簧路由。

## 页面（工大研助手 5 个主 Tab）

- **今日**：当前/下一节课 hero 卡、今日课程列表、快捷磁贴、待办勾选、天气卡片。
- **课表**：哈工大官方 12 节作息（下午 13:45 开始）、横向滑动切周（20 周）、7 天网格、点课程弹出液态玻璃课程详情弹层。
- **校内**：玻璃搜索框、校园服务 / 校园资讯分段切换、2 列服务卡片网格、详情弹层（空教室、校历、地图、校车、图书馆、体育馆、天气、办事指南）。
- **待办**：最近考试倒计时 hero、考试安排、待办勾选、玻璃弹窗查看考试详情。
- **我的**：主题模式（跟随系统/白天/夜间）、4 种色彩风格、液态玻璃开关、交互实验室（横幅/弹窗/底部弹层演示）、开源组件许可说明。

> 数据为本地示例数据；本原型主要用于体验交互与液态玻璃效果，尚未接入教务导入、成绩、真实天气与系统日历同步。

## 构建

环境：Flutter 3.50.3 stable、JDK 17、Android SDK（platform 36 / build-tools 36）。

```powershell
flutter pub get
flutter build apk --release
```

产物：
- `dist/HIT_Grad_Android-1.0.0-prototype.apk`（已编译好的 45.8 MB 通用 APK，可直接 `adb install` 或传到 Android 手机安装）
- `build/app/outputs/flutter-apk/app-release.apk`

## 模拟器验证截图

见 `screenshots/`：
- `01_today.png` 今日页（液态玻璃底栏覆盖滚动内容）
- `02_timetable.png` 课表（官方作息 13:45 / 18:30 / 20:30）
- `03_course_sheet.png` 课程详情停靠弹层
- `04_campus.png` 校内服务网格 + 玻璃搜索框 / 分段控件
- `05_tasks.png` 考试与待办
- `06_profile.png` 我的 / 外观设置
- `07_dark_mode.png` 夜间模式液态玻璃

已在 Android 16（API 36）x86_64 模拟器验证：安装启动、五个 Tab、课表切周、课程弹层、主题切换均正常；模拟器使用 SwiftShader 软件渲染且偶发 QEMU 崩溃，真机 GPU 上会更流畅。

## 许可

- `prism_ui`：GPL-3.0（见 `packages/prism_ui/LICENSE`、`LICENSE.prism_ui`）
- FlClash 图标字形：GPL-3.0（见 `LICENSE.flclash`）
- 本项目作为原型同样遵循 GPL-3.0 兼容方式使用上述组件。
