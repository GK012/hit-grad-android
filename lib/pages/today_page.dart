import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/course_sheet.dart';
import 'exam_task_page.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshWeather(false));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshWeather(bool force) async {
    final store = AppStore.instance;
    await HitWeatherService.fetchHarbinCampusWeather(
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
        final forecast = HitWeatherService.getCached();
        final week = tt == null ? 0 : GradTimeUtils.currentWeek(tt, nowMs);
        final unfinishedTasks = store.tasks.where((t) => !t.completed).toList();
        final session = store.session;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '工大研助手',
            actions: [
              IconButton(
                tooltip: '刷新天气',
                onPressed: () {
                  _refreshWeather(true);
                  showHitToast(context, '正在刷新哈尔滨校区天气…');
                },
                icon: const GlyphIcon(AppGlyphs.bolt),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 6, 16, 132),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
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
                            greetingHeadline(session?.studentName ?? '', now),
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
                        _refreshWeather(true);
                        showHitToast(context, '正在刷新哈尔滨校区天气…');
                      },
                      child: GlassPill(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GlyphIcon(AppGlyphs.sun, size: 16, color: colorScheme.primary),
                            const SizedBox(width: 4),
                            Text(
                              forecast != null
                                  ? '${forecast.currentTempC}°C ${forecast.currentDesc}'
                                  : '本部天气',
                              style: AppTextStyle.footnote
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

              // 下一节 / 正在进行的课程 Hero 卡
              _HeroCourseCard(
                slot: hero,
                nowMs: nowMs,
                onTap: hero == null ? null : () => showCourseDetail(context, hero.course, viewingWeek: week > 0 ? week : 1),
                onNavigate: hero == null || hero.course.classroom.isEmpty
                    ? null
                    : () => _navigateToClassroom(context, hero.course.classroom),
              ),
              const SizedBox(height: 14),

              // Bento 快捷磁贴
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      icon: AppGlyphs.sparkle,
                      value: '✨',
                      label: '智能速记',
                      tone: hitBlue,
                      onTap: () => pushHitPage<void>(context, const ExamTaskPage(openSmart: true)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: AppGlyphs.target,
                      value: '${store.exams.length}',
                      label: '考试安排',
                      tone: hitAmber,
                      onTap: () => pushHitPage<void>(context, const ExamTaskPage(initialSegment: 1)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: AppGlyphs.checkCircle,
                      value: '${unfinishedTasks.length}',
                      label: '待办清单',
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
                      GlyphIcon(AppGlyphs.computer, size: 32, color: colorScheme.primary),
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
                      FilledButton(
                        onPressed: () {
                          final page = (session != null && session.isLoggedIn())
                              ? const ImportTimetablePage()
                              : const GradLoginPage();
                          pushHitPage<void>(context, page);
                        },
                        child: Text(session != null && session.isLoggedIn() ? '去教务导入课表' : '登录教务导入课表'),
                      ),
                    ],
                  ),
                )
              else if (slots.isEmpty)
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                  child: Column(
                    children: [
                      GlyphIcon(AppGlyphs.sun, size: 32, color: colorScheme.primary),
                      const SizedBox(height: 8),
                      Text(
                        week > 0
                            ? '今天没有排课，祝科研顺利、论文高产！'
                            : '课表尚未开学或已结束，可调整开学日期',
                        textAlign: TextAlign.center,
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colorScheme.onSurface),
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
                    onTap: () => showCourseDetail(
                      context,
                      slot.course,
                      viewingWeek: week > 0 ? week : 1,
                    ),
                    onNavigate: slot.course.classroom.isNotEmpty &&
                            HitCampusMap.matchBuilding(slot.course.classroom) != null
                        ? () => _navigateToClassroom(context, slot.course.classroom)
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],

              SectionHeader(
                title: '科研与学习待办',
                action: TextButton(
                  onPressed: () => pushHitPage<void>(context, const ExamTaskPage()),
                  child: const Text('管理全部 >'),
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
                          '暂无未完成待办，试试「✨ 智能速记」粘贴群通知',
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                      Text(
                        '+ 添加',
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.primary),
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
                        if (index > 0) const HitDivider(indent: 56),
                        _TaskRow(
                          task: unfinishedTasks[index],
                          onToggle: () async {
                            final task = unfinishedTasks[index];
                            task.completed = !task.completed;
                            await store.saveTasks(store.tasks);
                          },
                        ),
                      ],
                    ],
                  ),
                ),

              const SizedBox(height: 16),
              HitCard(
                onPressed: () {
                  _refreshWeather(true);
                  showHitToast(context, '正在刷新哈尔滨校区天气…');
                },
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: hitCyan.withValues(alpha: 0.14),
                        shape: AppShape.all(16),
                      ),
                      child: const SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: GlyphIcon(AppGlyphs.sun, size: 26, color: hitCyan),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            forecast != null
                                ? '${forecast.campusName} ${forecast.currentTempC}°C ${forecast.currentDesc}'
                                : '哈尔滨校区天气',
                            style: AppTextStyle.headline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            forecast != null
                                ? 'Open-Meteo 逐小时预报 · 点击刷新'
                                : '点击获取哈尔滨校区实时天气',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const GlyphIcon(AppGlyphs.chevronForward, size: 18),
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
    this.onTap,
    this.onNavigate,
  });

  final TodayCourseSlot? slot;
  final int nowMs;
  final VoidCallback? onTap;
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final s = slot;
    if (s == null) {
      return Card(
        fill: colorScheme.primary,
        radius: 28,
        padding: const EdgeInsets.all(20),
        onPressed: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '今日无排课 / 已全部完成',
                    style: AppTextStyle.title3
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${GradTimeUtils.currentPeriodBanner(nowMs)} · 专注科研实验与文献阅读',
              style: AppTextStyle.subheadline.of(context).copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.82),
                  ),
            ),
          ],
        ),
      );
    }

    final isActive = s.status == 'ongoing';
    final total = (s.endMs - s.startMs).clamp(1, 1 << 30);
    final ratio = isActive ? ((nowMs - s.startMs) / total).clamp(0.0, 1.0) : 0.0;
    final remainingMin = ((s.endMs - nowMs) / 60000).ceil();

    return Card(
      onPressed: onTap,
      fill: colorScheme.primary,
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colorScheme.onPrimary.withValues(alpha: 0.18),
                  shape: AppShape.all(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: ShapeDecoration(
                          color: isActive
                              ? const Color(0xFF7CFFB2)
                              : colorScheme.onPrimary.withValues(alpha: 0.85),
                          shape: AppShape.all(999),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isActive ? '正在上课' : '接下来',
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Text(
                isActive
                    ? '至 ${s.endLabel}'
                    : GradTimeUtils.formatCountdown(s.startMs - nowMs),
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.86)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            s.course.name,
            style: AppTextStyle.title1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onPrimary, height: 1.18),
          ),
          const SizedBox(height: 8),
          Text(
            [
              '${s.startLabel}-${s.endLabel}',
              '第${s.course.beginSection}-${s.course.endSection()}节',
              if (s.course.teacher.isNotEmpty) s.course.teacher,
            ].join(' · '),
            style: AppTextStyle.footnote.of(context).copyWith(
                  color: colorScheme.onPrimary.withValues(alpha: 0.82),
                ),
          ),
          if (s.course.classroom.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onNavigate,
                    child: Text(
                      '📍 ${s.course.classroom}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onPrimary),
                    ),
                  ),
                ),
                if (onNavigate != null)
                  GestureDetector(
                    onTap: onNavigate,
                    behavior: HitTestBehavior.opaque,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: colorScheme.onPrimary.withValues(alpha: 0.18),
                        shape: AppShape.all(999),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Text(
                          '导航',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onPrimary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (isActive) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: colorScheme.onPrimary.withValues(alpha: 0.22)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: ratio,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colorScheme.onPrimary,
                            shape: AppShape.all(999),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '已进行 ${(ratio * 100).round()}% · 剩余 ${remainingMin < 0 ? 0 : remainingMin} 分钟',
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.85)),
            ),
          ],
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
    required this.tone,
    required this.onTap,
  });

  final Glyph icon;
  final String value;
  final String label;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: tone.withValues(alpha: 0.14),
              shape: AppShape.all(12),
            ),
            child: SizedBox.square(
              dimension: 34,
              child: Center(child: GlyphIcon(icon, size: 19, color: tone)),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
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
    final colorScheme = context.colorScheme;
    final course = slot.course;
    final isPast = slot.status == 'past';
    final isOngoing = slot.status == 'ongoing';
    return Opacity(
      opacity: isPast ? 0.55 : 1.0,
      child: Card(
        onPressed: onTap,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.startLabel,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    slot.endLabel,
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 4,
              height: 44,
              decoration: ShapeDecoration(
                color: isPast ? colorScheme.outlineVariant : color,
                shape: AppShape.all(999),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          course.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ),
                      if (isOngoing) ...[
                        const SizedBox(width: 8),
                        HitTag(label: '上课中', color: hitGreen),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      course.classroom.isNotEmpty ? course.classroom : '教室待定',
                      if (course.teacher.isNotEmpty) course.teacher,
                      '第${course.beginSection}-${course.endSection()}节',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (onNavigate != null && !isOngoing)
              GestureDetector(
                onTap: onNavigate,
                child: HitTag(label: '📍 导航', color: colorScheme.primary),
              )
            else
              GlyphIcon(AppGlyphs.chevronForward, size: 17, color: colorScheme.onSurfaceVariant),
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
    final colorScheme = context.colorScheme;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(18),
      onPressed: onToggle,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 22,
            height: 22,
            decoration: ShapeDecoration(
              color: task.completed ? colorScheme.primary : colorScheme.surfaceContainerHighest,
              shape: AppShape.all(7),
            ),
            child: task.completed
                ? GlyphIcon(AppGlyphs.check, size: 14, color: colorScheme.onPrimary)
                : null,
          ),
          const SizedBox(width: 10),
          HitTag(label: task.category, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              task.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onSurface),
            ),
          ),
          if (task.dueText.isNotEmpty) ...[
            const SizedBox(width: 6),
            Text(
              task.dueText,
              style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
