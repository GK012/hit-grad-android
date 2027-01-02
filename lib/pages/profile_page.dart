import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/calendar_service.dart';
import '../services/campus_map.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/import_export_sheet.dart';
import 'about_page.dart';
import 'privacy_policy_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _calendarSyncing = false;
  bool _showAdvisors = false;
  bool _editingNickname = false;
  final _nicknameCtrl = TextEditingController();
  final _customBaseCtrl = TextEditingController();
  final _schoolAdvisorCtrl = TextEditingController();
  final _enterpriseAdvisorCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final p = AppStore.instance.profile;
    _customBaseCtrl.text = p.customBaseName;
    _schoolAdvisorCtrl.text = p.schoolAdvisor;
    _enterpriseAdvisorCtrl.text = p.enterpriseAdvisor;
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _customBaseCtrl.dispose();
    _schoolAdvisorCtrl.dispose();
    _enterpriseAdvisorCtrl.dispose();
    super.dispose();
  }

  Future<void> _syncProfileRecommendations() async {
    HapticFeedback.lightImpact();
    final store = AppStore.instance;
    final profile = store.profile.copyWith(
      customBaseName: _customBaseCtrl.text.trim().isNotEmpty ? _customBaseCtrl.text.trim() : store.profile.customBaseName,
      schoolAdvisor: _schoolAdvisorCtrl.text.trim().isNotEmpty ? _schoolAdvisorCtrl.text.trim() : store.profile.schoolAdvisor,
      enterpriseAdvisor: _enterpriseAdvisorCtrl.text.trim().isNotEmpty ? _enterpriseAdvisorCtrl.text.trim() : store.profile.enterpriseAdvisor,
      talkTarget: ResearchHubHelper.recommendedTalkTarget(store.profile.track),
      configured: true,
    );
    await store.saveProfile(profile);

    final recCredits = ResearchHubHelper.recommendedCreditGoal(profile.track).toDouble();
    await store.saveAppearance(store.appearance.copyWith(creditGoal: recCredits));

    final recSources = ResearchHubHelper.recommendedMarketSourceIds(profile);
    final recKws = ResearchHubHelper.recommendedRadarKeywords(profile);
    final nextMarket = store.marketConfig;
    nextMarket.enabledSourceIds = {...nextMarket.enabledSourceIds, ...recSources}.toList();
    nextMarket.watchKeywords = {...nextMarket.watchKeywords, ...recKws}.toList();
    await store.saveMarketConfig(nextMarket);

    final hub = store.researchHub;
    final hasAnyDone = hub.milestones.any((m) => m.status != 'todo');
    if (!hasAnyDone && hub.initializedTrack != profile.track) {
      hub.initializedTrack = profile.track;
      hub.milestones = ResearchHubHelper.defaultMilestonesForTrack(profile.track);
      await store.saveResearchHub(hub);
    }

    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(profile);
    if (store.privacyAccepted) {
      HitWeatherService.fetchCityWeather(
        cityKey,
        demoMode: store.session?.demoMode == true,
        forceRefresh: true,
      );
    }
    if (mounted) {
      showHitToast(
        context,
        '已同步学分目标(${recCredits.toInt()})、推荐官网源、关注词与${findWeatherCity(cityKey).name}天气',
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _syncCalendar(GradTimetable? tt) async {
    if (_calendarSyncing) return;
    if (tt == null) {
      showHitToast(context, '请先导入或添加课表', level: BannerLevel.warning);
      return;
    }
    setState(() => _calendarSyncing = true);
    final res = await GradCalendarService.syncTimetable(tt);
    if (!mounted) return;
    setState(() => _calendarSyncing = false);
    showHitToast(
      context,
      res.message,
      level: res.success ? BannerLevel.success : BannerLevel.warning,
    );
  }

  void _exportIcs(GradTimetable? tt) {
    if (tt == null) {
      showHitToast(context, '请先导入或添加课表', level: BannerLevel.warning);
      return;
    }
    try {
      final ics = GradTimeUtils.exportToIcs(tt);
      Clipboard.setData(ClipboardData(text: ics));
      showHitToast(context, '已复制 ICS 日历文本到剪贴板', level: BannerLevel.success);
    } catch (_) {
      showHitToast(context, '复制 ICS 失败', level: BannerLevel.error);
    }
  }

  void _exportJson() {
    try {
      final json = AppStore.instance.exportSafeBackupJson();
      Clipboard.setData(ClipboardData(text: json));
      showHitToast(context, '已复制安全 JSON 备份（不含密码/Cookie/API Key）', level: BannerLevel.success);
    } catch (_) {
      showHitToast(context, '导出 JSON 备份失败', level: BannerLevel.error);
    }
  }

  Future<void> _logout() async {
    final store = AppStore.instance;
    final wasDemo = store.session?.demoMode == true;
    if (wasDemo) {
      await store.exitDemoModeCleanly();
    } else {
      await store.clearSession();
      await NativeBridge.clearAllCookies();
    }
    if (mounted) {
      showHitToast(context, wasDemo ? '已退出本地示例模式并清理示例数据' : '已退出当前研究生教务账号', level: BannerLevel.info);
    }
  }

  Future<void> _changeStartDate(GradTimetable tt) async {
    final controller = TextEditingController(text: GradTimeUtils.formatDateYMD(tt.startTimeMs));
    final picked = await showSheet<DateTime>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = sheetContext.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(sheetContext).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Text(
                  '调整第一教学周周一',
                  style: AppTextStyle.title3
                      .of(sheetContext, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  '格式：YYYY-MM-DD，自动归一到所在周的周一',
                  style: AppTextStyle.caption1
                      .of(sheetContext)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                HitTextField(controller: controller, hintText: '如 2026-08-31'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).maybePop(),
                      child: const Text('取消'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        final parts = controller.text.trim().split('-');
                        if (parts.length == 3) {
                          final y = int.tryParse(parts[0]);
                          final m = int.tryParse(parts[1]);
                          final d = int.tryParse(parts[2]);
                          if (y != null && m != null && d != null) {
                            Navigator.of(sheetContext).pop(DateTime(y, m, d));
                            return;
                          }
                        }
                        Navigator.of(sheetContext).pop(null);
                      },
                      child: const Text('确定'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([controller]);
    if (picked == null || !mounted) return;
    final store = AppStore.instance;
    final current = store.activeTimetable;
    if (current == null) return;
    current.startTimeMs = GradTimeUtils.mondayMsOf(picked.millisecondsSinceEpoch);
    await store.upsertTimetable(current, preserveOldManual: false, historyAction: '调整开学日期');
    if (mounted) showHitToast(context, '已调整开学日期', level: BannerLevel.success);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final settings = SettingsScope.of(context);
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final session = store.session;
        final loggedIn = session != null && session.isLoggedIn();
        final demo = session?.demoMode == true;
        final appearance = store.appearance;
        final tt = store.activeTimetable;
        final timetables = store.timetables;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '我的',
            actions: [
              IconButton(
                tooltip: '提示',
                onPressed: () => showHitToast(context, '工大研助手 · 本地数据优先', level: BannerLevel.info),
                icon: const GlyphIcon(AppGlyphs.sparkle),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + 4,
              16,
              NavigationDock.insetOf(context) + 24,
            ),
            children: [
              // 个人资料卡
              HitCard(
                padding: const EdgeInsets.all(18),
                child: Builder(builder: (context) {
                  final displayName = appearance.nickname.trim().isNotEmpty
                      ? appearance.nickname.trim()
                      : (loggedIn
                          ? (session.studentName.isNotEmpty ? session.studentName : '本部研究生')
                          : '哈工大研究生');
                  return Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: hitPrimaryFill(context), shape: BoxShape.circle),
                        child: Text(
                          firstGrapheme(displayName),
                          style: AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(color: const Color(0xFFFFFFFF)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              style: AppTextStyle.title2
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              loggedIn
                                  ? '学号：${session.studentId.isNotEmpty ? session.studentId : '已连接'} · 哈尔滨工业大学（本部）'
                                  : '未登录教务 · 可在工作台登录或体验示例数据',
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      HitTag(
                        label: demo ? '本地示例' : (loggedIn ? '已登录' : '本地模式'),
                        color: demo ? hitTeal : (loggedIn ? hitGreen : colorScheme.onSurfaceVariant),
                      ),
                    ],
                  );
                }),
              ),

              const SectionHeader(
                title: '培养身份与常驻基地',
                subtitle: '自动适配学分目标、科研台账模板、基地官网与当地天气',
              ),
              Builder(builder: (context) {
                final profile = store.profile;
                return HitCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('培养类别', style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final opt in gradTrackOptions)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                store.saveProfile(profile.copyWith(track: opt.id, talkTarget: opt.talkTarget));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: ShapeDecoration(
                                  color: profile.track == opt.id
                                      ? hitPrimaryFill(context)
                                      : SurfaceLevel.block.colorOf(colorScheme),
                                  shape: AppShape.all(999),
                                ),
                                child: Text(
                                  '${opt.shortLabel} (${opt.creditGoal}学分)',
                                  style: AppTextStyle.caption1.of(context, emphasized: profile.track == opt.id).copyWith(
                                        color: profile.track == opt.id
                                            ? const Color(0xFFFFFFFF)
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('常驻基地 / 校区', style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final base in gradBaseOptions)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                store.saveProfile(profile.copyWith(baseId: base.id));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: ShapeDecoration(
                                  color: profile.baseId == base.id
                                      ? hitPrimaryFill(context)
                                      : SurfaceLevel.block.colorOf(colorScheme),
                                  shape: AppShape.all(999),
                                ),
                                child: Text(
                                  base.shortLabel,
                                  style: AppTextStyle.caption1.of(context, emphasized: profile.baseId == base.id).copyWith(
                                        color: profile.baseId == base.id
                                            ? const Color(0xFFFFFFFF)
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (profile.baseId == 'enterprise') ...[
                        const SizedBox(height: 10),
                        Text('企业基地所在城市（用于当地天气）',
                            style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var i = 0; i < enterpriseCityKeys.length; i++)
                              GestureDetector(
                                onTap: () => store.saveProfile(profile.copyWith(enterpriseCityKey: enterpriseCityKeys[i])),
                                child: HitTag(
                                  label: enterpriseCityLabels[i],
                                  color: profile.enterpriseCityKey == enterpriseCityKeys[i]
                                      ? hitPrimaryText(context)
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        HitTextField(
                          controller: _customBaseCtrl,
                          hintText: '自定义企业/联培基地名称（如：航天五院基地）',
                          onChanged: (v) => store.saveProfile(profile.copyWith(customBaseName: v.trim())),
                        ),
                      ],
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => setState(() => _showAdvisors = !_showAdvisors),
                        child: Text(
                          _showAdvisors ? '收起校内 / 企业双导师设置 ▴' : '填写校内 / 企业双导师姓名（用于实践月报抬头）▾',
                          style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                        ),
                      ),
                      if (_showAdvisors) ...[
                        const SizedBox(height: 8),
                        HitTextField(
                          controller: _schoolAdvisorCtrl,
                          hintText: '校内导师姓名（也可在查人员页一键设置）',
                          onChanged: (v) => store.saveProfile(profile.copyWith(schoolAdvisor: v.trim())),
                        ),
                        const SizedBox(height: 8),
                        HitTextField(
                          controller: _enterpriseAdvisorCtrl,
                          hintText: '企业 / 基地导师姓名（选填）',
                          onChanged: (v) => store.saveProfile(profile.copyWith(enterpriseAdvisor: v.trim())),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _syncProfileRecommendations,
                          child: const Text('一键同步学分目标、基地情报源与天气'),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const SectionHeader(
                title: '外观',
                subtitle: '跟随系统 / 白天 / 夜间 + 悬浮液态玻璃 + 课表样式',
              ),
              HitCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(AppGlyphs.sun, size: 19, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          '外观主题',
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                        const Spacer(),
                        Text(
                          appearance.themeMode == 'dark'
                              ? '夜间模式'
                              : (appearance.themeMode == 'light' ? '白天模式' : '跟随系统'),
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: hitPrimaryText(context)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _PillToggle(
                            label: '跟随系统',
                            active: settings.themeMode == ThemeMode.system,
                            onTap: () => settings.setThemeMode(ThemeMode.system),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PillToggle(
                            label: '白天',
                            active: settings.themeMode == ThemeMode.light,
                            onTap: () => settings.setThemeMode(ThemeMode.light),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PillToggle(
                            label: '夜间',
                            active: settings.themeMode == ThemeMode.dark,
                            onTap: () => settings.setThemeMode(ThemeMode.dark),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const HitDivider(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '自定义称呼',
                                style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                appearance.nickname.isNotEmpty ? appearance.nickname : '未设置（默认显示教务姓名）',
                                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            _nicknameCtrl.text = appearance.nickname;
                            setState(() => _editingNickname = !_editingNickname);
                          },
                          child: Text(_editingNickname ? '收起' : '修改'),
                        ),
                      ],
                    ),
                    if (_editingNickname) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: HitTextField(
                              controller: _nicknameCtrl,
                              hintText: '输入称呼（最多 24 字，留空恢复默认）',
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final t = _nicknameCtrl.text.trim();
                              final safe = t.length > 24 ? t.substring(0, 24) : t;
                              store.saveAppearance(appearance.copyWith(nickname: safe));
                              setState(() => _editingNickname = false);
                              showHitToast(context, '已更新称呼', level: BannerLevel.success);
                            },
                            child: const Text('保存'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    const HitDivider(),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        GlyphIcon(AppGlyphs.palette, size: 19, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          '色彩风格',
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: SegmentedControl<ColorStyle>(
                        segments: const [
                          (ColorStyle.vivid, '鲜明'),
                          (ColorStyle.tinted, '淡彩'),
                          (ColorStyle.soft, '柔和'),
                          (ColorStyle.monochrome, '极简'),
                        ],
                        value: settings.colorStyle,
                        onChanged: settings.setColorStyle,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const HitDivider(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        GlyphIcon(AppGlyphs.liquidGlass, size: 19, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '液态玻璃',
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'prism_ui 实时折射 shader、雾化与光晕',
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: settings.liquidGlass,
                          onChanged: settings.setLiquidGlass,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const HitDivider(),
                    const SizedBox(height: 14),
                    Text(
                      '课表样式',
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _PillToggle(
                            label: '胶囊玻璃',
                            active: appearance.timetableStyle == 'capsule',
                            onTap: () => store.saveAppearance(appearance.copyWith(timetableStyle: 'capsule')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PillToggle(
                            label: '经典网格',
                            active: appearance.timetableStyle == 'classic',
                            onTap: () => store.saveAppearance(appearance.copyWith(timetableStyle: 'classic')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _PillToggle(
                            label: '柔和玻璃色板',
                            active: appearance.paletteStyle == 'pastel',
                            onTap: () => store.saveAppearance(appearance.copyWith(paletteStyle: 'pastel')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PillToggle(
                            label: '经典饱和色板',
                            active: appearance.paletteStyle == 'vivid',
                            onTap: () => store.saveAppearance(appearance.copyWith(paletteStyle: 'vivid')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SectionHeader(
                title: '课表同步与备份',
                subtitle: '系统日历 / ICS / JSON 安全备份 / 校历校准',
              ),
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _ActionRow(
                      title: _calendarSyncing ? '正在同步到手机系统日历…' : '同步当前课表到手机系统日历',
                      subtitle: '写入手机系统日历并设置课前 15 分钟提醒',
                      onTap: () => _syncCalendar(tt),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '导出标准 ICS 日历文本',
                      subtitle: '复制到剪贴板，可导入任意日历应用',
                      onTap: () => _exportIcs(tt),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '导入 ICS 课表文本',
                      subtitle: '粘贴标准 .ics 日历文本一键生成课表',
                      onTap: () => showImportTextSheet(context, mode: 'ics'),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '导出安全 JSON 备份',
                      subtitle: '备份全部课表/待办/考试/外观（不含账号凭据）',
                      onTap: _exportJson,
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '从 JSON 备份恢复数据',
                      subtitle: '粘贴此前导出的 JSON 备份文本一键还原',
                      onTap: () => showImportTextSheet(context, mode: 'json'),
                    ),
                    if (tt != null && tt.termCode.isNotEmpty) ...[
                      const HitDivider(indent: 14),
                      _ActionRow(
                        title: '按哈工大官方校历一键校准当前课表',
                        subtitle: GradTimeUtils.resolveHitCalendar(tt.termCode).calendarLabel,
                        onTap: () async {
                          final info = GradTimeUtils.resolveHitCalendar(tt.termCode);
                          tt.startTimeMs = GradTimeUtils.defaultTermStartMs(tt.termCode);
                          if (tt.totalWeeks < info.totalWeeks) tt.totalWeeks = info.totalWeeks;
                          await store.upsertTimetable(tt);
                          if (context.mounted) {
                            showHitToast(context, '已对齐哈工大校历：第一周周一 ${info.startDateYmd}',
                                level: BannerLevel.success);
                          }
                        },
                      ),
                    ],
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '调整当前课表开学日期',
                      subtitle: tt != null
                          ? '当前第一周周一：${GradTimeUtils.formatFullDateCn(tt.startTimeMs)} · 作息已对齐下午13:45/晚18:30'
                          : '暂无课表',
                      onTap: () {
                        if (tt == null) {
                          showHitToast(context, '暂无课表', level: BannerLevel.warning);
                        } else {
                          _changeStartDate(tt);
                        }
                      },
                    ),
                  ],
                ),
              ),

              SectionHeader(title: '已保存课表（${timetables.length}）'),
              if (timetables.isEmpty)
                HitCard(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '暂无本地课表，可在工作台导入教务课表、导入 ICS 或手动添加课程',
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                  ),
                )
              else
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < timetables.length; i++) ...[
                        if (i > 0) const HitDivider(indent: 14),
                        PressSurface(
                          fill: const Color(0x00000000),
                          shape: AppShape.all(16),
                          onPressed: () async {
                            await store.setActiveTimetable(timetables[i].id);
                            if (context.mounted) {
                              showHitToast(context, '已切换至：${timetables[i].name}', level: BannerLevel.success);
                            }
                          },
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            timetables[i].name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyle.subheadline
                                                .of(context, emphasized: true)
                                                .copyWith(color: colorScheme.onSurface),
                                          ),
                                        ),
                                        if (tt?.id == timetables[i].id) ...[
                                          const SizedBox(width: 6),
                                          HitTag(label: '当前', color: colorScheme.primary),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${timetables[i].courses.length} 条课程 · 开学 ${GradTimeUtils.formatDateYMD(timetables[i].startTimeMs)}',
                                      style: AppTextStyle.caption1
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final ok = await showHitConfirm(
                                    context,
                                    title: '删除课表',
                                    message: '确定删除「${timetables[i].name}」吗？此操作不可撤销。',
                                    confirmText: '删除',
                                    destructive: true,
                                  );
                                  if (!ok) return;
                                  await store.deleteTimetable(timetables[i].id);
                                  if (context.mounted) {
                                    showHitToast(context, '已删除课表', level: BannerLevel.info);
                                  }
                                },
                                child: const Text('删除'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              if (Platform.isAndroid) ...[
                const SectionHeader(title: '桌面小组件与实时提醒'),
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _ActionRow(
                        title: '一键添加桌面小组件（4×2）',
                        subtitle: '在手机桌面直接看下一节课、封楼预警、雨课堂 DDL 与校园卡余额',
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          store.syncWidgetAndLiveBoard();
                          final ok = await NativeBridge.pinHomeWidget();
                          if (context.mounted) {
                            showHitToast(
                              context,
                              ok
                                  ? '已发起桌面小组件添加请求，请在系统弹窗确认'
                                  : '当前桌面不支持一键固定，请长按手机桌面空白处 → 添加小组件 → 工大研助手',
                              level: ok ? BannerLevel.success : BannerLevel.info,
                            );
                          }
                        },
                      ),
                      const HitDivider(indent: 14),
                      _ActionRow(
                        title: store.liveNotificationEnabled ? '通知栏实时课程看板（已开启）' : '通知栏实时课程看板（已关闭）',
                        subtitle: '静音常驻展示当前/下一节课倒计时与临近 DDL，锁屏可见',
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          final next = !store.liveNotificationEnabled;
                          final ok = await NativeBridge.setLiveNotification(next);
                          if (ok || !next) {
                            await store.setLiveNotificationEnabled(next && ok);
                            store.syncWidgetAndLiveBoard();
                          }
                          if (context.mounted) {
                            showHitToast(
                              context,
                              (next && ok)
                                  ? '已开启通知栏实时课程/DDL 倒计时看板'
                                  : (!next ? '已关闭通知栏实时看板' : '未授予通知权限，无法显示实时看板'),
                              level: (next && !ok) ? BannerLevel.warning : BannerLevel.success,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],

              const SectionHeader(title: '合规与关于'),
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _ActionRow(
                      title: '隐私政策与用户协议',
                      subtitle: '查看数据保护说明、撤回同意与清除数据',
                      onTap: () => pushHitPage<void>(context, const PrivacyPolicyPage(initialTab: 0)),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '关于工大研助手',
                      subtitle: 'v2.0.0 (${Platform.isIOS ? 'iOS' : 'Android'}) · 非官方声明、联系开发者与备案信息',
                      onTap: () => pushHitPage<void>(context, const AboutPage()),
                    ),
                  ],
                ),
              ),
              if (loggedIn) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _logout,
                    child: Text(demo ? '退出本地示例模式' : '退出当前教务登录'),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Center(
                child: Text(
                  '工大研助手 ${Platform.isIOS ? 'iOS' : 'Android'} · 本地优先存储',
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PillToggle extends StatelessWidget {
  const _PillToggle({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: active ? hitPrimaryFill(context) : SurfaceLevel.block.colorOf(colorScheme),
          shape: AppShape.all(16),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.footnote
              .of(context, emphasized: active)
              .copyWith(color: active ? const Color(0xFFFFFFFF) : colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(16),
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GlyphIcon(AppGlyphs.chevronForward, size: 15, color: colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
