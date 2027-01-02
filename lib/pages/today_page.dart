import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_link_engine.dart';
import '../services/campus_map.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/course_sheet.dart';
import '../widgets/v2_sheets.dart';
import 'campus_card_page.dart';
import 'exam_task_page.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';
import 'rain_classroom_page.dart';
import 'research_hub_page.dart';
import 'web_browser_page.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AppStore.instance.privacyAccepted) {
        _refreshWeather(false);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshWeather(bool force) async {
    final store = AppStore.instance;
    if (!store.privacyAccepted) return;
    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(store.profile);
    await HitWeatherService.fetchCityWeather(
      cityKey,
      demoMode: store.session?.demoMode == true,
      forceRefresh: force,
    );
    if (mounted) setState(() {});
  }

  Future<void> _navigateToClassroom(BuildContext context, String classroom) async {
    final building = HitCampusMap.matchBuilding(classroom);
    if (building == null) {
      showHitToast(context, '暂未匹配到该教室对应的哈工大教学楼坐标', level: BannerLevel.warning);
      return;
    }
    final ok = await HitCampusMap.openNavigation(building, classroom);
    if (!ok && context.mounted) {
      showHitToast(context, '无法打开地图应用', level: BannerLevel.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final nowMs = now.millisecondsSinceEpoch;
        final tt = store.activeTimetable;
        final slots = GradTimeUtils.todaySlots(tt, nowMs);
        final ongoing = slots.where((s) => s.status == 'ongoing').toList();
        final upcoming = slots.where((s) => s.status == 'upcoming').toList();
        final hero = ongoing.isNotEmpty ? ongoing.first : (upcoming.isNotEmpty ? upcoming.first : null);
        final cityKey = ResearchHubHelper.effectiveWeatherCityKey(store.profile);
        final cityPreset = findWeatherCity(cityKey);
        final forecast = HitWeatherService.getCached(cityKey);
        final week = tt == null ? 0 : GradTimeUtils.currentWeek(tt, nowMs);
        final unfinishedTasks = store.tasks.where((t) => !t.completed).toList();
        final session = store.session;
        final displayName = store.appearance.nickname.trim().isNotEmpty
            ? store.appearance.nickname.trim()
            : (session?.studentName ?? '');
        final hub = store.researchHub;
        final profile = store.profile;
        final isRemote = ResearchHubHelper.isRemoteBase(profile.baseId);
        final showResearchHero = hero == null &&
            (ResearchHubHelper.isPhdOrSpecial(profile.track) || isRemote || hub.outputs.isNotEmpty);
        final researchHero = showResearchHero
            ? ResearchHubHelper.buildHeroSummary(hub, profile, nowMs)
            : null;
        final cardSnap = store.cardSnapshot;
        final doneMs = hub.milestones.where((m) => m.status == 'done').length;
        final alerts = CampusLinkEngine.matchBuildingAlerts(
          slots.isNotEmpty ? slots.map((s) => s.course).toList() : (tt?.courses ?? const []),
          store.marketItems,
          nowMs,
        );
        final unifiedDdls = CampusLinkEngine.collectUnifiedDeadlines(
          exams: store.exams,
          tasks: store.tasks,
          rainReport: store.rainReport,
          hub: hub,
          nowMs: nowMs,
          windowDays: 30,
        );

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '今日',
            actions: [
              IconButton(
                tooltip: '全局速搜',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  showSpotlightSearchSheet(context, onOpenTab: widget.onOpenTab);
                },
                icon: const GlyphIcon(AppGlyphs.search),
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
              // 顶部问候 + 基地/城市天气胶囊
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${GradTimeUtils.formatDateCn(nowMs)} · ${weekdayFull[now.weekday - 1]}'
                            '${tt != null && week > 0 ? ' · 第 $week 周' : ''}',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            greetingHeadline(displayName, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.title1
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _refreshWeather(true);
                        showHitToast(context, '正在刷新${cityPreset.name}实时天气…');
                      },
                      child: GlassPill(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GlyphIcon(AppGlyphs.sun, size: 15, color: hitPrimaryText(context)),
                            const SizedBox(width: 4),
                            Text(
                              forecast != null
                                  ? '${forecast.campusName} ${forecast.currentTempC}°C ${forecast.currentDesc}'
                                  : '${cityPreset.name}天气',
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 示例模式清晰状态条
              if (session?.demoMode == true) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '当前处于离线示例体验模式（模拟课表与数据）',
                          style: AppTextStyle.caption1.of(context).copyWith(color: hitPrimaryText(context)),
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          await store.exitDemoModeCleanly();
                          if (context.mounted) {
                            showHitToast(context, '已退出示例模式，本地示例数据已清理', level: BannerLevel.info);
                          }
                        },
                        child: Text(
                          '退出示例',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: hitPrimaryText(context)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 封楼 / 教学楼变动跨模块自动预警横幅
              if (alerts.isNotEmpty) ...[
                GestureDetector(
                  onTap: () {
                    final u = alerts.first.noticeUrl;
                    if (u.startsWith('http://') || u.startsWith('https://')) {
                      openInAppBrowser(context, alerts.first.noticeTitle, u);
                    } else {
                      widget.onOpenTab(2);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: hitAmber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: hitAmber.withValues(alpha: 0.5), width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '⚠️ 教学楼变动预警 · ${alerts.first.buildingName}',
                                style: AppTextStyle.footnote
                                    .of(context, emphasized: true)
                                    .copyWith(color: hitAmber),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                alerts.first.noticeTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurface),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('查看 ›', style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitAmber)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 顶部焦点卡：当前/下一节课程 OR 科研培养倒计时焦点 OR 空闲状态（无课表时不展示重复空态卡）
              if (hero != null)
                _HeroCourseCard(
                  slot: hero,
                  nowMs: nowMs,
                  courseColor: courseColorOf(
                    hero.course.name,
                    hero.course.colorIndex,
                    store.appearance.colorSeed,
                  ),
                  onTap: () => showCourseDetail(context, hero.course, viewingWeek: week > 0 ? week : 1),
                  onNavigate: hero.course.classroom.isEmpty
                      ? null
                      : () => _navigateToClassroom(context, hero.course.classroom),
                )
              else if (researchHero != null)
                _ResearchHeroCard(
                  summary: researchHero,
                  onTap: () => pushHitPage<void>(context, ResearchHubPage(initialTab: researchHero.targetTab)),
                )
              else if (tt != null)
                _IdleHeroCard(
                  allDone: slots.isNotEmpty,
                  nowMs: nowMs,
                  forecast: forecast,
                ),
              if (hero != null || researchHero != null || tt != null) const SizedBox(height: 14),

              // 统一动态 DDL 雷达（自动聚合：考试 + 雨课堂作业 + 科研截稿/里程碑 + 带日期待办）
              if (unifiedDdls.isNotEmpty) ...[
                SectionHeader(
                  title: '近期 DDL 雷达',
                  subtitle: '自动聚合考试 · 雨课堂 · 科研',
                ),
                HitCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < unifiedDdls.take(4).length; i++) ...[
                        if (i > 0)
                          Container(
                            height: 0.5,
                            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                          ),
                        Builder(builder: (_) {
                          final ddl = unifiedDdls[i];
                          final tint = ddl.urgent ? colorScheme.error : hitPrimaryText(context);
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              if (ddl.source == 'rain') {
                                pushHitPage<void>(context, const RainClassroomPage());
                              } else if (ddl.source == 'output' || ddl.source == 'milestone') {
                                pushHitPage<void>(
                                  context,
                                  ResearchHubPage(initialTab: ddl.source == 'output' ? 2 : 0),
                                );
                              } else if (ddl.source == 'exam') {
                                pushHitPage<void>(context, const ExamTaskPage(initialSegment: 1));
                              } else {
                                pushHitPage<void>(context, const ExamTaskPage());
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              child: Row(
                                children: [
                                  HitTag(label: ddl.sourceBadge, color: tint),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ddl.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyle.footnote
                                              .of(context, emphasized: true)
                                              .copyWith(color: colorScheme.onSurface),
                                        ),
                                        if (ddl.subtitle.isNotEmpty || ddl.dueText.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            [ddl.subtitle, ddl.dueText].where((s) => s.isNotEmpty).join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyle.caption2
                                                .of(context)
                                                .copyWith(color: colorScheme.onSurfaceVariant),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    ddl.daysLeft <= 0 ? '今天' : '${ddl.daysLeft}天',
                                    style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: tint),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Bento 三宫格快捷磁贴（本部=校园卡，异地基地=科研台账；考试；待办）
              Row(
                children: [
                  Expanded(
                    child: isRemote
                        ? _StatTile(
                            icon: AppGlyphs.profiles,
                            value: '$doneMs/${hub.milestones.length}',
                            label: '科研台账',
                            sub: '报告 ${hub.talks.length}/${profile.talkTarget}',
                            tone: hitIndigo,
                            onTap: () => pushHitPage<void>(context, const ResearchHubPage()),
                          )
                        : _StatTile(
                            icon: AppGlyphs.exchanges,
                            value: cardSnap != null ? '¥${cardSnap.balance.amount}' : '校园卡',
                            label: '本部一卡通',
                            sub: cardSnap?.spending != null
                                ? '今日 ¥${cardSnap!.spending!.today}'
                                : '查余额/流水',
                            tone: hitPrimaryText(context),
                            onTap: () => pushHitPage<void>(context, const CampusCardPage()),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: AppGlyphs.target,
                      value: '${store.exams.length} 场',
                      label: '考试安排',
                      sub: store.exams.isNotEmpty ? store.exams.first.courseName : '暂无登记',
                      tone: hitAmber,
                      onTap: () => pushHitPage<void>(context, const ExamTaskPage(initialSegment: 1)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: AppGlyphs.checkCircle,
                      value: '${unfinishedTasks.length} 项',
                      label: '待办清单',
                      sub: '科研/组会/作业',
                      tone: hitGreen,
                      onTap: () => pushHitPage<void>(context, const ExamTaskPage()),
                    ),
                  ),
                ],
              ),

              SectionHeader(
                title: '今日课程',
                subtitle: tt == null
                    ? '尚未导入课表'
                    : (slots.isEmpty ? '今天没有排课' : '共 ${slots.length} 节课程'),
                action: TextButton(
                  onPressed: () => widget.onOpenTab(1),
                  child: const Text('完整课表'),
                ),
              ),
              if (tt == null)
                HitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      GlyphIcon(AppGlyphs.computer, size: 32, color: hitPrimaryText(context)),
                      const SizedBox(height: 8),
                      Text(
                        '还没有导入本部研究生课表',
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '支持教务导入、ICS 导入或手动添加课程',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final page = (session != null && session.isLoggedIn())
                                    ? const ImportTimetablePage()
                                    : const GradLoginPage();
                                pushHitPage<void>(context, page);
                              },
                              child: Text(session != null && session.isLoggedIn() ? '去教务导入课表' : '登录教务导入课表'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () async {
                              await store.enableDemoMode();
                              if (context.mounted) {
                                showHitToast(context, '已载入本地示例课表，可完整体验全部功能', level: BannerLevel.success);
                                widget.onOpenTab(1);
                              }
                            },
                            child: const Text('体验示例'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else if (slots.isEmpty)
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: Column(
                    children: [
                      GlyphIcon(AppGlyphs.sun, size: 30, color: hitPrimaryText(context)),
                      const SizedBox(height: 8),
                      Text(
                        week > 0 ? '今天没有排课，祝科研顺利、论文高产！' : '课表尚未开学或已结束，可调整开学日期',
                        textAlign: TextAlign.center,
                        style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                )
              else
                for (final slot in slots) ...[
                  _CourseRow(
                    slot: slot,
                    color: courseColorOf(
                        slot.course.name, slot.course.colorIndex, store.appearance.colorSeed),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      showCourseDetail(context, slot.course, viewingWeek: week > 0 ? week : 1);
                    },
                    onNavigate: slot.course.classroom.isNotEmpty &&
                            HitCampusMap.matchBuilding(slot.course.classroom) != null
                        ? () => _navigateToClassroom(context, slot.course.classroom)
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],

              SectionHeader(
                title: '科研与学习待办',
                action: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        pushHitPage<void>(context, const ExamTaskPage(openSmart: true));
                      },
                      child: HitTag(
                        label: '智能速记',
                        color: hitPrimaryText(context),
                        icon: AppGlyphs.sparkle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () => pushHitPage<void>(context, const ExamTaskPage()),
                      child: const Text('全部 ›'),
                    ),
                  ],
                ),
              ),
              if (unfinishedTasks.isEmpty)
                HitCard(
                  onPressed: () => pushHitPage<void>(context, const ExamTaskPage(openSmart: true)),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '暂无未完成待办，点击使用「智能速记」粘贴群通知自动识别',
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                      Text(
                        '+ 添加',
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: hitPrimaryText(context)),
                      ),
                    ],
                  ),
                )
              else
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var index = 0; index < unfinishedTasks.length && index < 4; index++) ...[
                        if (index > 0) const HitDivider(indent: 52),
                        _TaskRow(
                          task: unfinishedTasks[index],
                          onToggle: () async {
                            HapticFeedback.selectionClick();
                            final task = unfinishedTasks[index];
                            task.completed = !task.completed;
                            await store.saveTasks(store.tasks);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroCourseCard extends StatelessWidget {
  const _HeroCourseCard({
    required this.slot,
    required this.nowMs,
    required this.courseColor,
    this.onTap,
    this.onNavigate,
  });

  final TodayCourseSlot slot;
  final int nowMs;
  final Color courseColor;
  final VoidCallback? onTap;
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final isActive = slot.status == 'ongoing';
    final total = (slot.endMs - slot.startMs).clamp(1, 1 << 30);
    final ratio = isActive ? ((nowMs - slot.startMs) / total).clamp(0.0, 1.0) : 0.0;
    final remainingMin = ((slot.endMs - nowMs) / 60000).ceil();

    return HitCard(
      onPressed: onTap,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HitTag(
                label: isActive ? '正在上课' : '接下来',
                color: isActive ? hitGreen : courseColor,
              ),
              const Spacer(),
              Text(
                isActive ? '还剩 $remainingMin 分钟 · 至 ${slot.endLabel}' : GradTimeUtils.formatCountdown(slot.startMs - nowMs),
                style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(
                      color: isActive ? hitGreen : hitAmber,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            slot.course.name,
            style: AppTextStyle.title2.of(context, emphasized: true).copyWith(color: cs.onSurface, height: 1.2),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    '${slot.startLabel}–${slot.endLabel}',
                    '第${slot.course.beginSection}-${slot.course.endSection()}节',
                    if (slot.course.teacher.isNotEmpty) slot.course.teacher,
                  ].join(' · '),
                  style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant),
                ),
              ),
              if (slot.course.classroom.isNotEmpty)
                GestureDetector(
                  onTap: onNavigate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: ShapeDecoration(
                      color: hitPrimaryFill(context).withValues(alpha: 0.12),
                      shape: AppShape.all(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlyphIcon(AppGlyphs.target, size: 13, color: hitPrimaryText(context)),
                        const SizedBox(width: 4),
                        Text(
                          slot.course.classroom,
                          style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 5,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: cs.outlineVariant.withValues(alpha: 0.35)),
                    ),
                    FractionallySizedBox(
                      widthFactor: ratio,
                      child: const ColoredBox(color: hitGreen),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResearchHeroCard extends StatelessWidget {
  const _ResearchHeroCard({required this.summary, required this.onTap});

  final ResearchHeroSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return HitCard(
      onPressed: onTap,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HitTag(label: summary.badge, color: hitPrimaryText(context)),
              const Spacer(),
              HitTag(
                label: summary.countdownText,
                color: summary.isUrgent ? cs.error : hitAmber,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summary.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  summary.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                ),
              ),
              Text(
                '进入台账 ›',
                style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IdleHeroCard extends StatelessWidget {
  const _IdleHeroCard({
    required this.allDone,
    required this.nowMs,
    required this.forecast,
  });

  final bool allDone;
  final int nowMs;
  final CampusWeatherForecast? forecast;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return HitCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  allDone ? '今日课程已全部完成' : '今日无排课',
                  style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: cs.onSurface),
                ),
              ),
              if (forecast != null)
                HitTag(
                  label: '${forecast!.campusName} ${forecast!.currentTempC}°C ${forecast!.currentDesc}',
                  color: hitCyan,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${GradTimeUtils.currentPeriodBanner(nowMs)} · 专注科研实验与文献阅读',
            style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.sub,
    required this.tone,
    required this.onTap,
  });

  final Glyph icon;
  final String value;
  final String label;
  final String sub;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 18,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlyphIcon(icon, size: 15, color: tone),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    required this.slot,
    required this.color,
    required this.onTap,
    this.onNavigate,
  });

  final TodayCourseSlot slot;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final done = slot.status == 'past';
    return Opacity(
      opacity: done ? 0.72 : 1.0,
      child: HitCard(
        onPressed: onTap,
        radius: 18,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 44,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot.course.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      '${slot.startLabel}–${slot.endLabel}',
                      if (slot.course.classroom.isNotEmpty) slot.course.classroom,
                      if (slot.course.teacher.isNotEmpty) slot.course.teacher,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (onNavigate != null)
              GestureDetector(
                onTap: onNavigate,
                child: HitTag(label: '导航', color: hitPrimaryText(context), icon: AppGlyphs.target),
              ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.onToggle});

  final GradTaskItem task;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(14),
      onPressed: onToggle,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: task.completed ? hitGreen : const Color(0x00000000),
              border: Border.all(
                color: task.completed ? hitGreen : cs.onSurfaceVariant,
                width: 1.6,
              ),
            ),
            child: task.completed
                ? const GlyphIcon(AppGlyphs.check, size: 13, color: Color(0xFFFFFFFF))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(
                        color: task.completed ? cs.onSurfaceVariant : cs.onSurface,
                        decoration: task.completed ? TextDecoration.lineThrough : null,
                      ),
                ),
                if (task.dueText.isNotEmpty || task.category.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    [task.category, task.dueText].where((e) => e.isNotEmpty).join(' · '),
                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
