import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../icons/app_glyphs.dart';
import '../widgets/common.dart';
import '../widgets/course_sheet.dart';

const int _currentWeek = 16;
const double _periodHeight = 46;
const double _timeColumnWidth = 36;

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  late final PageController _controller = PageController(
    initialPage: _currentWeek - 1,
  );
  int _week = _currentWeek;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToWeek(int week) {
    final target = week.clamp(1, 20);
    if (target == _week) return;
    _controller.animateToPage(
      target - 1,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final dates = _weekDates(_week);

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '课表',
        actions: [
          IconButton(
            tooltip: '同步课表',
            onPressed: () {
              BannerHost.maybeOf(
                context,
              )?.show('已按哈工大教学日历校准：第 $_week 周', level: BannerLevel.success);
            },
            icon: const GlyphIcon(AppGlyphs.sync),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
        children: [
          // 周次切换栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                IconButton(
                  tooltip: '上一周',
                  onPressed: _week > 1 ? () => _goToWeek(_week - 1) : null,
                  icon: const GlyphIcon(AppGlyphs.chevronBack),
                ),
                Expanded(
                  child: PressSurface(
                    fill: const Color(0x00000000),
                    shape: AppShape.all(16),
                    onPressed: _week == _currentWeek
                        ? null
                        : () => _goToWeek(_currentWeek),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.92,
                                end: 1,
                              ).animate(animation),
                              child: child,
                            ),
                          ),
                          child: Text(
                            '第 $_week 周',
                            key: ValueKey(_week),
                            style: AppTextStyle.title2
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '2026 秋季学期 · ${dates.first.month}月${dates.first.day}日-${dates.last.month}月${dates.last.day}日',
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        if (_week != _currentWeek) ...[
                          const SizedBox(height: 4),
                          HitTag(
                            label: '点此回到本周',
                            color: colorScheme.primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一周',
                  onPressed: _week < 20 ? () => _goToWeek(_week + 1) : null,
                  icon: const GlyphIcon(AppGlyphs.chevronForward),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 横向滑动切周 + 官方作息网格
          SizedBox(
            height: 34 + 12 * _periodHeight + 6,
            child: PageView(
              controller: _controller,
              onPageChanged: (index) => setState(() => _week = index + 1),
              children: [
                for (var week = 1; week <= 20; week++)
                  _WeekGrid(week: week, dates: _weekDates(week)),
              ],
            ),
          ),

          const SizedBox(height: 8),
          Row(
            children: [
              GlassPill(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GlyphIcon(
                      AppGlyphs.clock,
                      size: 15,
                      color: colorScheme.primary,
                    ),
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
                '共 ${sampleCourses.length} 门 · 13.5 学分',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<DateTime> _weekDates(int week) {
    final monday = DateTime(2026, 8, 31).add(Duration(days: (week - 1) * 7));
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.week, required this.dates});

  final int week;
  final List<DateTime> dates;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final today = DateTime.now();
    final gridHeight = 12 * _periodHeight;

    const periodLabels = <int, String>{
      1: '08:00',
      3: '10:00',
      5: '13:45',
      7: '15:45',
      9: '18:30',
      11: '20:30',
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final dayWidth = (constraints.maxWidth - _timeColumnWidth) / 7;
        return Column(
          children: [
            // 星期 + 日期表头
            SizedBox(
              height: 34,
              child: Row(
                children: [
                  const SizedBox(width: _timeColumnWidth),
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _DayHeader(
                        date: dates[i],
                        isToday:
                            dates[i].year == today.year &&
                            dates[i].month == today.month &&
                            dates[i].day == today.day,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: gridHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 节次时间列
                  SizedBox(
                    width: _timeColumnWidth,
                    height: gridHeight,
                    child: Stack(
                      children: [
                        for (final entry in periodLabels.entries)
                          Positioned(
                            left: 0,
                            top: (entry.key - 1) * _periodHeight,
                            height: _periodHeight,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  entry.value,
                                  style: AppTextStyle.caption2.of(context).copyWith(
                                        fontSize: 9,
                                        color: colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.8),
                                      ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // 7 天课程
                  for (var day = 1; day <= 7; day++)
                    SizedBox(
                      width: dayWidth,
                      height: gridHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // 背景横向分隔线
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _GridLinesPainter(
                                color: colorScheme.outlineVariant.withValues(
                                  alpha: 0.35,
                                ),
                                slotHeight: _periodHeight,
                              ),
                            ),
                          ),
                          for (final course in sampleCourses.where(
                            (c) => c.weekday == day,
                          ))
                            Positioned(
                              left: 1.5,
                              right: 1.5,
                              top: (course.startPeriod - 1) * _periodHeight + 2,
                              height:
                                  (course.endPeriod - course.startPeriod + 1) *
                                      _periodHeight -
                                  4,
                              child: _CourseBlock(course: course),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date, required this.isToday});

  final DateTime date;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          width: 22,
          height: 22,
          decoration: ShapeDecoration(
            color: isToday ? colorScheme.primary : const Color(0x00000000),
            shape: AppShape.all(999),
          ),
          child: Center(
            child: Text(
              '${date.day}',
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(
                    fontSize: 11,
                    height: 1,
                    color: isToday
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                  ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          weekdayName(date.weekday),
          style: AppTextStyle.caption2
              .of(context)
              .copyWith(
                fontSize: 9.5,
                color: isToday
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ],
    );
  }
}

class _CourseBlock extends StatelessWidget {
  const _CourseBlock({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    final fill = Color.alphaBlend(
      course.color.withValues(alpha: dark ? 0.24 : 0.13),
      SurfaceLevel.card.colorOf(colorScheme),
    );
    return PressSurface(
      fill: fill,
      shape: AppShape.all(10),
      side: BorderSide(
        color: course.color.withValues(alpha: dark ? 0.5 : 0.32),
        width: 0.8,
      ),
      onPressed: () => showCourseDetail(context, course),
      padding: const EdgeInsets.fromLTRB(4, 4, 3, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 14,
            height: 3,
            decoration: ShapeDecoration(
              color: course.color,
              shape: AppShape.all(999),
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Text(
              course.name,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(
                    fontSize: 10,
                    height: 1.15,
                    color: colorScheme.onSurface,
                  ),
            ),
          ),
          if (course.endPeriod - course.startPeriod >= 1)
            Text(
              '@${course.room}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.caption2
                  .of(context)
                  .copyWith(
                    fontSize: 8.5,
                    height: 1.1,
                    color: course.color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
        ],
      ),
    );
  }
}

class _GridLinesPainter extends CustomPainter {
  const _GridLinesPainter({required this.color, required this.slotHeight});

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
  }

  @override
  bool shouldRepaint(_GridLinesPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.slotHeight != slotHeight;
}
