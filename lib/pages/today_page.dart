import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../icons/app_glyphs.dart';
import '../widgets/common.dart';
import '../widgets/course_sheet.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  final _done = <String>{};

  Course? _activeCourse(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    for (final c in sampleCourses) {
      if (c.weekday != now.weekday) continue;
      final start = minutesOf(c.startTime);
      final end = minutesOf(c.endTime);
      if (minutes >= start && minutes <= end) return c;
    }
    return null;
  }

  Course? _nextCourse(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    final today =
        sampleCourses.where((c) => c.weekday == now.weekday).toList()
          ..sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
    for (final c in today) {
      if (minutesOf(c.startTime) > minutes) return c;
    }
    return null;
  }

  List<Course> _todayCourses(DateTime now) {
    final list = sampleCourses
        .where((c) => c.weekday == now.weekday)
        .toList()
      ..sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
    if (list.isNotEmpty) return list;
    // 周末无课时展示下周一的课程。
    return sampleCourses.where((c) => c.weekday == 1).toList()
      ..sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final now = DateTime.now();
    final active = _activeCourse(now);
    final next = _nextCourse(now);
    final hero = active ?? next;
    final today = _todayCourses(now);
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '工大研助手',
        actions: [
          IconButton(
            tooltip: '通知',
            onPressed: () {
              BannerHost.maybeOf(
                context,
              )?.show('暂无新的课程通知', level: BannerLevel.info);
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
                        _greeting(now),
                        style: AppTextStyle.title1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${now.month}月${now.day}日 ${weekdayName(now.weekday)} · 第 16 教学周',
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                GlassPill(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlyphIcon(
                        AppGlyphs.sun,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${todayWeather.temp} ${todayWeather.condition}',
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 今日主课程大卡片
          _HeroCourseCard(
            course: hero,
            isActive: active != null,
            onTap: hero == null ? null : () => showCourseDetail(context, hero),
          ),
          const SizedBox(height: 14),

          // 快捷数据磁贴
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: AppGlyphs.clock,
                  value: '${today.length}',
                  label: '今日课程',
                  tone: hitBlue,
                  onTap: () => widget.onOpenTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  icon: AppGlyphs.checkCircle,
                  value: '${sampleTodos.where((t) => !_done.contains(t.id)).length}',
                  label: '待办事项',
                  tone: hitAmber,
                  onTap: () => widget.onOpenTab(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  icon: AppGlyphs.target,
                  value: '${sampleExams.first.daysLeft}天',
                  label: '距首场考试',
                  tone: hitRose,
                  onTap: () => widget.onOpenTab(3),
                ),
              ),
            ],
          ),

          SectionHeader(
            title: active != null ? '今日课程' : '今日课程',
            subtitle: today.isEmpty
                ? '周末没有排课'
                : '${weekdayName(now.weekday)} · 共 ${today.length} 节课程',
            action: TextButton(
              onPressed: () => widget.onOpenTab(1),
              child: const Text('完整课表'),
            ),
          ),
          if (today.isEmpty)
            HitCard(
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              child: Column(
                children: [
                  GlyphIcon(AppGlyphs.sun, size: 34, color: colorScheme.primary),
                  const SizedBox(height: 8),
                  Text(
                    '今天没有课，好好休息',
                    style: AppTextStyle.headline
                        .of(context)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                ],
              ),
            )
          else
            for (final course in today) ...[
              _CourseRow(
                course: course,
                isActive: active?.id == course.id,
                isDone: active == null && _isPast(course, now),
                onTap: () => showCourseDetail(context, course),
              ),
              const SizedBox(height: 10),
            ],

          SectionHeader(
            title: '待办事项',
            action: TextButton(
              onPressed: () => widget.onOpenTab(3),
              child: const Text('全部'),
            ),
          ),
          HitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final (index, todo) in sampleTodos.indexed) ...[
                  if (index > 0)
                    HitDivider(
                      indent: 56,
                    ),
                  PressSurface(
                    fill: const Color(0x00000000),
                    shape: AppShape.all(18),
                    onPressed: () => setState(() {
                      if (!_done.add(todo.id)) _done.remove(todo.id);
                    }),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: 24,
                          height: 24,
                          decoration: ShapeDecoration(
                            color: _done.contains(todo.id)
                                ? colorScheme.primary
                                : colorScheme.surfaceContainerHighest,
                            shape: AppShape.all(8),
                          ),
                          child: _done.contains(todo.id)
                              ? GlyphIcon(
                                  AppGlyphs.check,
                                  size: 15,
                                  color: colorScheme.onPrimary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                todo.title,
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(
                                      color: _done.contains(todo.id)
                                          ? colorScheme.onSurfaceVariant
                                          : colorScheme.onSurface,
                                      decoration: _done.contains(todo.id)
                                          ? TextDecoration.lineThrough
                                          : TextDecoration.none,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${todo.subtitle} · ${todo.due}',
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        HitTag(label: todo.tag, color: colorScheme.primary),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          HitCard(
            onPressed: () => widget.onOpenTab(2),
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
                      child: GlyphIcon(
                        AppGlyphs.sun,
                        size: 26,
                        color: hitCyan,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${todayWeather.city} ${todayWeather.temp} ${todayWeather.condition}',
                        style: AppTextStyle.headline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '最高 ${todayWeather.high} · 最低 ${todayWeather.low} · ${todayWeather.wind}',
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
  }

  bool _isPast(Course course, DateTime now) {
    if (course.weekday != now.weekday) return false;
    final minutes = now.hour * 60 + now.minute;
    return minutes > minutesOf(course.endTime);
  }

  String _greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 6) return '夜深了';
    if (hour < 11) return '上午好';
    if (hour < 14) return '中午好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }
}

class _HeroCourseCard extends StatelessWidget {
  const _HeroCourseCard({
    required this.course,
    required this.isActive,
    required this.onTap,
  });

  final Course? course;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final now = DateTime.now();
    final course = this.course;

    if (course == null) {
      return Card(
        fill: colorScheme.primary,
        radius: 28,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '今天的课程已结束',
              style: AppTextStyle.title2
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              '整理好笔记，早点休息',
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.8)),
            ),
          ],
        ),
      );
    }

    final start = minutesOf(course.startTime);
    final end = minutesOf(course.endTime);
    final current = now.hour * 60 + now.minute;
    final total = (end - start).clamp(1, 1 << 30);
    final ratio = isActive ? ((current - start) / total).clamp(0.0, 1.0) : 0.0;
    final prefix = isActive ? '正在进行' : '下一节课';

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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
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
                        prefix,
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
                course.periodsText,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(
                      color: colorScheme.onPrimary.withValues(alpha: 0.82),
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            course.name,
            style: AppTextStyle.title1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onPrimary, height: 1.18),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              GlyphIcon(
                AppGlyphs.clock,
                size: 17,
                color: colorScheme.onPrimary.withValues(alpha: 0.88),
              ),
              const SizedBox(width: 6),
              Text(
                '${course.timeRange}  ·  ${course.room}',
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(
                      color: colorScheme.onPrimary.withValues(alpha: 0.9),
                    ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${course.teacher} · ${course.weeks}',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onPrimary.withValues(alpha: 0.72)),
          ),
          if (isActive) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: colorScheme.onPrimary.withValues(alpha: 0.22),
                    ),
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
            const SizedBox(height: 8),
            Text(
              '已进行 ${(ratio * 100).round()}% · 剩余 ${(end - current).clamp(0, 999)} 分钟',
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.85),
                  ),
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
            style: AppTextStyle.title2
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    required this.course,
    required this.isActive,
    required this.isDone,
    required this.onTap,
  });

  final Course course;
  final bool isActive;
  final bool isDone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final faded = isDone ? 0.55 : 1.0;
    return Opacity(
      opacity: faded,
      child: Card(
        onPressed: onTap,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.startTime,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    course.endTime,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Container(
              width: 4,
              height: 44,
              decoration: ShapeDecoration(
                color: course.color,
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
                          style: AppTextStyle.headline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 8),
                        HitTag(label: '进行中', color: colorScheme.primary),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${course.room} · ${course.teacher} · ${course.periodsText}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            GlyphIcon(
              AppGlyphs.chevronForward,
              size: 17,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
