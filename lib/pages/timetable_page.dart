import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/course_sheet.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';

const double _periodHeight = 54;
const double _timeColumnWidth = 40;

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  int _week = 1;
  String _lastTimetableId = '';
  bool _initialized = false;

  void _syncWeek(AppStore store) {
    final tt = store.activeTimetable;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cur = tt == null ? 1 : GradTimeUtils.currentWeek(tt, nowMs);
    final maxW = tt?.totalWeeks ?? 20;
    final clampedCur = cur.clamp(1, maxW);
    if (!_initialized || (tt?.id ?? '') != _lastTimetableId) {
      _week = clampedCur;
      _lastTimetableId = tt?.id ?? '';
      _initialized = true;
    } else if (_week > maxW) {
      _week = maxW;
    }
  }

  void _switchWeek(int delta, GradTimetable? tt) {
    final maxW = tt?.totalWeeks ?? 24;
    final target = (_week + delta).clamp(1, maxW);
    if (target == _week) return;
    setState(() => _week = target);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        _syncWeek(store);
        final tt = store.activeTimetable;
        final appearance = store.appearance;
        final now = DateTime.now();
        final nowMs = now.millisecondsSinceEpoch;
        final curWeek = tt == null ? 0 : GradTimeUtils.currentWeek(tt, nowMs);
        final coursesInWeek = tt == null
            ? <GradCourse>[]
            : tt.courses.where((c) => c.weeks.contains(_week)).toList();
        final totalCourses = tt?.courses.length ?? 0;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '课表',
            actions: [
              IconButton(
                tooltip: '复制本周课表',
                onPressed: () {
                  if (tt == null) {
                    showHitToast(context, '暂无课表可分享', level: BannerLevel.warning);
                    return;
                  }
                  Clipboard.setData(ClipboardData(text: GradTimeUtils.buildWeeklyScheduleText(tt, _week)));
                  showHitToast(context, '已复制本周课表摘要到剪贴板', level: BannerLevel.success);
                },
                icon: const GlyphIcon(AppGlyphs.copy),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(12, topInset + 4, 12, 132),
            children: [
              // 周次与视图操作栏
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '第 $_week 周',
                                style: AppTextStyle.title2
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(width: 6),
                              if (tt != null)
                                HitTag(label: '${coursesInWeek.length} 门', color: colorScheme.primary),
                              if (tt != null && curWeek > 0 && _week != curWeek) ...[
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => setState(() => _week = curWeek.clamp(1, tt.totalWeeks)),
                                  child: HitTag(label: '回本周', color: colorScheme.primary),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tt == null
                                ? '未导入课表 · 下午13:45 / 晚18:30'
                                : '${tt.name} · 下午13:45 / 晚18:30（左右滑动切周）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '上一周',
                      onPressed: _week > 1 ? () => _switchWeek(-1, tt) : null,
                      icon: const GlyphIcon(AppGlyphs.chevronBack, size: 18),
                    ),
                    IconButton(
                      tooltip: '下一周',
                      onPressed: tt != null && _week < tt.totalWeeks ? () => _switchWeek(1, tt) : null,
                      icon: const GlyphIcon(AppGlyphs.chevronForward, size: 18),
                    ),
                    const SizedBox(width: 2),
                    TextButton(
                      onPressed: () => showTimetableSettingsSheet(context),
                      child: const Text('样式'),
                    ),
                    const SizedBox(width: 2),
                    IconButton.filled(
                      tooltip: '添加课程',
                      onPressed: () => showAddCourseSheet(context),
                      icon: const GlyphIcon(AppGlyphs.add, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (tt == null)
                _EmptyTimetable(
                  onImport: () {
                    final session = store.session;
                    pushHitPage<void>(
                      context,
                      (session != null && session.isLoggedIn())
                          ? const ImportTimetablePage()
                          : const GradLoginPage(),
                    );
                  },
                  onAdd: () => showAddCourseSheet(context),
                )
              else
                GestureDetector(
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0;
                    if (vx < -250) {
                      _switchWeek(1, tt);
                    } else if (vx > 250) {
                      _switchWeek(-1, tt);
                    }
                  },
                  child: Column(
                    children: [
                      _WeekHeader(
                        week: _week,
                        timetable: tt,
                        isCurrentWeek: _week == curWeek,
                        today: now,
                      ),
                      const SizedBox(height: 6),
                      _WeekGrid(
                        timetable: tt,
                        week: _week,
                        appearance: appearance,
                        colorScheme: colorScheme,
                        now: now,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              if (tt != null)
                Row(
                  children: [
                    GlassPill(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlyphIcon(AppGlyphs.clock, size: 14, color: colorScheme.primary),
                          const SizedBox(width: 5),
                          Text(
                            '左右滑动切换周次',
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '共 $totalCourses 条课程 · 第 $_week 周 ${coursesInWeek.length} 门',
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyTimetable extends StatelessWidget {
  const _EmptyTimetable({required this.onImport, required this.onAdd});

  final VoidCallback onImport;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return HitCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          GlyphIcon(AppGlyphs.computer, size: 36, color: colorScheme.primary),
          const SizedBox(height: 10),
          Text(
            '还没有课表',
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            '登录本部研究生教务一键导入，或粘贴 ICS / 手动添加课程',
            textAlign: TextAlign.center,
            style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(onPressed: onImport, child: const Text('导入教务课表')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(onPressed: onAdd, child: const Text('+ 手动添加')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '在「我的」中可粘贴标准 .ics 文本导入课表',
            style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.week,
    required this.timetable,
    required this.isCurrentWeek,
    required this.today,
  });

  final int week;
  final GradTimetable timetable;
  final bool isCurrentWeek;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      decoration: ShapeDecoration(
        color: SurfaceLevel.card.colorOf(colorScheme),
        shape: AppShape.all(16),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _timeColumnWidth,
            child: Center(
              child: Text(
                '节',
                style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ),
          ),
          for (var day = 1; day <= 7; day++)
            Expanded(
              child: Builder(
                builder: (context) {
                  final isToday = isCurrentWeek && today.weekday == day;
                  DateTime? date;
                  if (timetable.startTimeMs > 0) {
                    date = GradTimeUtils.dateOf(timetable.startTimeMs, week, day);
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: ShapeDecoration(
                      color: isToday ? colorScheme.primary.withValues(alpha: 0.14) : const Color(0x00000000),
                      shape: AppShape.all(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          weekdayShort[day - 1],
                          style: AppTextStyle.caption1
                              .of(context, emphasized: isToday)
                              .copyWith(
                                color: isToday ? colorScheme.primary : colorScheme.onSurface,
                                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                              ),
                        ),
                        if (date != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            '${date.month}/${date.day}',
                            style: AppTextStyle.caption2.of(context).copyWith(
                                  fontSize: 9,
                                  color: isToday ? colorScheme.primary : colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.timetable,
    required this.week,
    required this.appearance,
    required this.colorScheme,
    required this.now,
  });

  final GradTimetable timetable;
  final int week;
  final GradAppearanceConfig appearance;
  final ColorScheme colorScheme;
  final DateTime now;

  bool _isCourseFinished(GradCourse course) {
    if (!appearance.fadePastCourses) return false;
    final nowMs = now.millisecondsSinceEpoch;
    final curWeek = GradTimeUtils.currentWeek(timetable, nowMs);
    if (week < curWeek) return true;
    if (week > curWeek) return false;
    final todayDow = GradTimeUtils.dayOfWeek(nowMs);
    if (course.dayOfWeek < todayDow) return true;
    if (course.dayOfWeek > todayDow) return false;
    final nowMins = now.hour * 60 + now.minute;
    final pEnd = officialPeriods[(course.endSection() - 1).clamp(0, 11)];
    return nowMins >= pEnd.endMinutes();
  }

  @override
  Widget build(BuildContext context) {
    final gridHeight = 12 * _periodHeight;
    final classic = appearance.timetableStyle == 'classic';
    return Container(
      decoration: ShapeDecoration(
        color: SurfaceLevel.card.colorOf(colorScheme),
        shape: AppShape.all(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 左侧节次时间列
          SizedBox(
            width: _timeColumnWidth,
            height: gridHeight,
            child: Column(
              children: [
                for (final p in officialPeriods)
                  Container(
                    height: _periodHeight,
                    width: _timeColumnWidth,
                    decoration: BoxDecoration(
                      border: (p.index == 5 || p.index == 9)
                          ? Border(
                              top: BorderSide(
                                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                                width: 0.8,
                              ),
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${p.index}',
                          style: AppTextStyle.caption2.of(context).copyWith(
                                fontSize: 10,
                                fontWeight: (p.index == 1 || p.index == 5 || p.index == 9)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: (p.index == 1 || p.index == 5 || p.index == 9)
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                        ),
                        Text(
                          p.startLabel(),
                          style: AppTextStyle.caption2.of(context).copyWith(
                                fontSize: 7.5,
                                height: 1.15,
                                color: (p.index == 5 || p.index == 9)
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                        ),
                        Text(
                          p.endLabel(),
                          style: AppTextStyle.caption2.of(context).copyWith(
                                fontSize: 7,
                                height: 1.15,
                                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                              ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // 7 天课程列
          for (var day = 1; day <= 7; day++)
            Expanded(
              child: SizedBox(
                height: gridHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (classic)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _GridPainter(
                            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                            slotHeight: _periodHeight,
                          ),
                        ),
                      ),
                    for (final course in timetable.courses.where(
                        (c) => c.dayOfWeek == day && c.weeks.contains(week)))
                      Positioned(
                        left: classic ? 1.5 : 2,
                        right: classic ? 1.5 : 2,
                        top: (course.beginSection - 1) * _periodHeight + 2,
                        height: course.sectionCount * _periodHeight - 4,
                        child: Opacity(
                          opacity: _isCourseFinished(course) ? 0.45 : 1.0,
                          child: _CourseBlock(
                            course: course,
                            appearance: appearance,
                            classic: classic,
                            onTap: () => showCourseDetail(context, course, viewingWeek: week),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CourseBlock extends StatelessWidget {
  const _CourseBlock({
    required this.course,
    required this.appearance,
    required this.classic,
    required this.onTap,
  });

  final GradCourse course;
  final GradAppearanceConfig appearance;
  final bool classic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = courseColorOf(course.name, course.colorIndex, appearance.colorSeed);
    final capsule = capsuleStyleOf(course.name, course.colorIndex, appearance.colorSeed);
    final pastel = appearance.paletteStyle == 'pastel';
    final titleColor = classic ? const Color(0xFFFFFFFF) : (pastel ? capsule.titleColor : const Color(0xFFFFFFFF));
    final subColor = classic
        ? const Color(0xFFE6F0FF)
        : (pastel ? capsule.subColor : const Color(0xFFE8F1FF));

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Column(
        mainAxisAlignment: classic ? MainAxisAlignment.start : MainAxisAlignment.center,
        crossAxisAlignment: classic ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text(
            course.name,
            textAlign: classic ? TextAlign.start : TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              height: 1.18,
              fontWeight: classic ? FontWeight.w600 : FontWeight.w700,
              color: titleColor,
            ),
          ),
          if (appearance.showRoom && course.classroom.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              classic ? '@${course.classroom}' : course.classroom,
              textAlign: classic ? TextAlign.start : TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 8.5, height: 1.15, color: subColor, fontWeight: FontWeight.w500),
            ),
          ],
          if (appearance.showTeacher && course.teacher.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              course.teacher,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 8, height: 1.1, color: subColor),
            ),
          ],
        ],
      ),
    );

    final decoration = classic
        ? ShapeDecoration(
            color: color,
            shape: AppShape.all(8),
          )
        : ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: pastel
                  ? [
                      capsule.bgTop.withValues(alpha: 0.90),
                      capsule.bgBottom.withValues(alpha: 0.70),
                    ]
                  : [
                      color.withValues(alpha: 0.90),
                      color.withValues(alpha: 0.72),
                    ],
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xE6FFFFFF), width: 0.8),
            ),
            shadows: const [
              BoxShadow(color: Color(0x160F172A), blurRadius: 10, offset: Offset(0, 3)),
            ],
          );

    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: decoration,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(classic ? 8 : 14),
          child: content,
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.color, required this.slotHeight});

  final Color color;
  final double slotHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.6;
    for (var i = 1; i < 12; i++) {
      final y = i * slotHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    canvas.drawLine(const Offset(0, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.slotHeight != slotHeight;
}
