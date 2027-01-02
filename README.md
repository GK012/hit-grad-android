# 工大研助手 · Android 完整功能版（Flutter + prism_ui）

工大研助手 Android 客户端，面向哈尔滨工业大学（本部）研究生，完整移植原 HarmonyOS/ArkTS 版的全部核心功能，界面与交互基于 FlClash 的 [`prism_ui`](https://github.com/chen08209/prism_ui)（GPL-3.0）。

> 非官方校园效率工具，与哈尔滨工业大学官方无隶属关系。全部数据本地优先存储，不设开发者服务器。

## 🚀 v2.0.0 升级亮点（与鸿蒙 NEXT 2.0 同步）

1. **校园卡充值流畅度与支付宝跳转彻底修复**
   - 原生层（[MainActivity.kt](android/app/src/main/kotlin/com/gongz/hitgrad/MainActivity.kt)）通过 `WebViewFlutterAndroidExternalApi` 接管 WebView 客户端，同时拦截**主框架与 iframe** 的自定义协议跳转（解决支付宝 H5 SDK 隐藏 iframe 拉起失败的问题）、解析 `intent://` 并支持 `browser_fallback_url`、关闭多窗口防止 POST 支付表单丢失、去除 UA 中的 `; wv` 标识，并在 [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml) 补齐支付应用 `<queries>` 声明；[web_browser_page.dart](lib/pages/web_browser_page.dart) 新增支付页快捷条一键用系统浏览器兜底。
   - 校园卡页（[campus_card_page.dart](lib/pages/campus_card_page.dart)）升级为「有缓存秒开仪表盘 + 后台静默刷新」，并增加示例模式拦截与全链路错误提示。
2. **原生 Android 桌面微件 & 状态栏实时课表提醒**
   - 新增可调尺寸 `4×2` 原生桌面小组件（[HitGradWidget.kt](android/app/src/main/kotlin/com/gongz/hitgrad/HitGradWidget.kt)），支持在「我的」中一键固定到桌面，直览当前/下节课、教学楼预警、临近 DDL 与校园卡余额；
   - 新增**状态栏静默倒计时常驻提醒**（`LiveClassNotificationManager`），上课前后自动显示实时倒计时。
3. **跨模块智能联动（[campus_link_engine.dart](lib/services/campus_link_engine.dart)）**
   - **封楼/停电自动联动课表**：71 校站近期紧急通知自动匹配当日课表教室并在「今日」顶部预警；
   - **统一动态 DDL 雷达**：整合考试、长江雨课堂未交作业（5 路并发加速 + 持久化缓存）、科研成果三段式截稿与培养里程碑；
   - **全局 Spotlight 万能速搜** & **一二校区/科学园校车实时倒计时与空教室面板**（[v2_sheets.dart](lib/widgets/v2_sheets.dart)）。
4. **导师免 Key「真实学术画像」与科研「一键组会周报」**
   - 「查人员」新增 **Crossref 哈工大论文学术画像**页签（无需任何 API Key，严格校验哈工大署名、展示近 6 年发文趋势、高频期刊、合作团队与可点击 DOI）；
   - 「科研中枢」补齐成果卡片编辑与删除二次确认，新增**一键生成周五组会周报**（自动复制 Markdown/微信格式）。
5. **新手体验重构与大屏适配**
   - 首次启动 2 步新手引导向导、退出示例模式无污染清理、全应用去除工程黑话、修复色彩风格持久化/隐私同意后自动拉取校内通知/平板横屏自适应左侧导航栏与 Android 返回键优先回首页。

## 功能清单

- **今日**：自动计算当前教学周；正在上课 / 下一节课 Hero 卡与实时倒计时；今日课程时间轴（含 📍 导航）；考试 / 待办快捷入口；未完成待办勾选；哈尔滨校区实时天气（Open-Meteo，免 Key）与上下课双时段天气。
- **课表**：哈工大官方 12 节作息（08:00–22:15，下午 13:45 / 晚间 18:30）；7×12 周网格、左右滑动切周、回本周；「胶囊玻璃 / 经典网格」双样式、柔和/经典双色板、显示教室/教师、已结束课程浅色显示、一键换配色；手动添加/编辑/删除课程与组会；课程详情（进度环、改色、天气、教学楼地图导航、编辑/删除）；复制本周课表文本。
- **校内（官方直连）**：
  - **71 个哈工大官方源**：校级核心 7、研究生院硕博专项 8、全部 32 个学部学院官网、全校职能部处与异地研究院 24，可在「官网筛选与 AI 设置」自由勾选、分组全选/清空、自定义 RSS/网页源；自动折叠例行值班/心理预约等低优先通知；分类筛选、来源筛选、收藏、关键词雷达高亮。
  - **全校官方精准检索**：直连 `today.hit.edu.cn` 站内检索 + 本地官方库 + 就业网，自动读取候选通知完整正文进行二次重排与片段摘录；零 API Key 即可用。
  - **可选 BYOK AI 原文精读**（OpenAI 兼容接口：DeepSeek / 通义千问 / 硅基流动 / 火山方舟 / Gemini / OpenAI，密钥仅存本机）：带 `[1]` 引用的精准问答、单篇 AI 原文划重点、硕博要事简报、就业简报。
  - **就业查询**：直连 `job.hit.edu.cn` 招聘信息、专场宣讲与就业公告 + 今日哈工大招聘栏，支持关键词查询、类型筛选、硕博优先、国防重点/央企/世界 500 强标识、收藏。
- **工作台**：账号与双会话状态（yjsgl / gcourse）；学分与 GPA 进度环；考试倒计时与待办概览；「✨ 智能速记」；空教室/场地课表入口与本部教学楼一键地图导航；教务课表导入、ICS 课表导入；研究生院与校内通知、研究生常用入口聚合。
- **科研待办与考试**：科研/组会/论文/作业/考试分类待办、考试安排登记；「✨ 一句话智能录入」（本地规则引擎 + 可选 BYOK AI 双引擎），粘贴群通知自动解析日期、时间、教学楼、座位与备注；考试/待办删除与导航。
- **成绩与绩点**：登录后查询本部研究生已公布成绩，按学期筛选，统计已修学分、加权均分与 4.0 制参考 GPA，支持离线缓存与网页通道兜底。
- **本部研究生教务登录与课表导入**：应用内 WebView 完成统一身份认证 → 自动进入研究生管理系统并校验学号/姓名 → 自动预桥接课程系统（双系统独立 Cookie 持久化，RFC 6265 最长路径优先）；支持选择学期、校准/调整开学日期、一键导入；VPN 网关要求浏览器校验时自动切换「网页通道」在已认证上下文中直接读取课表/成绩。
- **课表同步与备份**：「我的」中支持同步到 Android 系统日历（课前 15 分钟提醒、重复同步去重）、导出/导入标准 ICS、导出安全 JSON 备份/恢复（不含 Cookie、学号与 API Key）、按哈工大官方校历校准、调整开学日期、多课表切换与删除。
- **本地示例体验模式**：无学号可一键载入离线合成课表、成绩、待办、考试与示例通知，完整体验全部功能且不发任何学校网络请求。
- **外观与合规**：白天/夜间纯色模式、4 种色彩风格、液态玻璃开关；首次启动隐私政策同意；隐私政策与用户协议、清除全部本地数据并撤回同意；关于页非官方声明与开源许可。

## 本地持久化

课表、待办、考试、成绩缓存、外观、校内通知/就业缓存与教务会话保存在应用私有目录 `hit_grad_store.json`；教务 Cookie 通过 Android WebView CookieManager 持久化。可选 AI 的 Base URL / API Key / Model 仅保存在本机配置中。

## 权限说明

- `INTERNET` / `ACCESS_NETWORK_STATE`：登录教务、导入课表/成绩、抓取官方通知与就业、天气、免 Key 学术画像与可选 AI。
- `READ_CALENDAR` / `WRITE_CALENDAR`：仅在主动点击「同步当前课表到手机系统日历」时申请。
- `POST_NOTIFICATIONS`：仅在 Android 13+ 主动开启「状态栏实时课表提醒」时申请。
- Android 清单启用 `usesCleartextTraffic` 以访问 `http://*.vpn.hit.edu.cn:1080` 校内研究生教务 VPN 地址。

## 构建

环境：Flutter 3.50.3 stable、JDK 17、Android SDK（platform 36 / build-tools 36）。

```bash
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
flutter build apk --release
```

产物：
- `build/app/outputs/flutter-apk/app-release.apk`（`v2.0.0+20007`，同时产出 arm64-v8a 精简包与全架构通用包，支持从 1.4.1 / 1.5.0 正式版直接覆盖安装）。

依赖：`http`、`html`、`path_provider`、`url_launcher`、`webview_flutter`、`prism_ui`（本地 path 包）。

## 许可

- `prism_ui`：GPL-3.0（见 `packages/prism_ui/LICENSE`、`LICENSE.prism_ui`）
- FlClash 图标字形：GPL-3.0（见 `LICENSE.flclash`）
- 本项目遵循 GPL-3.0 兼容方式使用上述组件。
