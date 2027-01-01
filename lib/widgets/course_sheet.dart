import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'common.dart';

Future<void> showCourseDetail(
  BuildContext context,
  GradCourse course, {
  int viewingWeek = 1,
}) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _CourseSheet(
      courseId: course.id,
      viewingWeek: viewingWeek,
      hostContext: context,
    ),
  );
}

class _CourseSheet extends StatefulWidget {
  const _CourseSheet({required this.courseId, required this.viewingWeek, required this.hostContext});

  final String courseId;
  final int viewingWeek;
  final BuildContext hostContext;

  @override
  State<_CourseSheet> createState() => _CourseSheetState();
}

class _CourseSheetState extends State<_CourseSheet> {
  bool _weatherRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureWeather());
  }

  Future<void> _ensureWeather({bool forceRefresh = false}) async {
    final store = AppStore.instance;
    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(store.profile);
    if (!forceRefresh && (HitWeatherService.getCached(cityKey) != null || _weatherRequested)) return;
    _weatherRequested = true;
    await HitWeatherService.fetchCityWeather(
      cityKey,
      forceRefresh: forceRefresh,
      demoMode: store.session?.demoMode == true,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final tt = store.activeTimetable;
        final matches = tt?.courses.where((c) => c.id == widget.courseId).toList() ?? [];
        if (tt == null || matches.isEmpty) {
          return SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const HitSheetGrabber(),
                  const SizedBox(height: 18),
                  const Text('该课程已被删除'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('关闭'),
                  ),
                ],
              ),
            ),
          );
        }
        final course = matches.first;
        return _CourseDetailBody(
          course: course,
          timetable: tt,
          viewingWeek: widget.viewingWeek,
          hostContext: widget.hostContext,
          onRetryWeather: () => _ensureWeather(forceRefresh: true),
        );
      },
    );
  }
}

class _CourseDetailBody extends StatelessWidget {
  const _CourseDetailBody({
    required this.course,
    required this.timetable,
    required this.viewingWeek,
    required this.hostContext,
    required this.onRetryWeather,
  });

  final GradCourse course;
  final GradTimetable timetable;
  final int viewingWeek;
  final BuildContext hostContext;
  final VoidCallback onRetryWeather;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final appearance = store.appearance;
    final accent = courseColorOf(course.name, course.colorIndex, appearance.colorSeed);
    final curWeek = GradTimeUtils.currentWeek(timetable);
    final progress = courseProgressOf(course, curWeek <= 0 ? 1 : curWeek);
    final building = HitCampusMap.matchBuilding(course.classroom);
    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(store.profile);
    final cityPreset = findWeatherCity(cityKey);
    final forecast = HitWeatherService.getCached(cityKey);
    final beginIdx = (course.beginSection - 1).clamp(0, 11);
    final endIdx = (course.endSection() - 1).clamp(beginIdx, 11);
    final pStart = officialPeriods[beginIdx];
    final pEnd = officialPeriods[endIdx];
    final targetDate = timetable.startTimeMs > 0
        ? GradTimeUtils.dateOf(timetable.startTimeMs, viewingWeek, course.dayOfWeek)
        : DateTime.now();
    final ymd = '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
    final weather = HitWeatherService.buildClassWeather(
      forecast,
      ymd,
      pStart.startHour,
      pStart.startLabel(),
      pEnd.endHour,
      pEnd.endLabel(),
    );

    Future<void> cycleColor() async {
      final curIdx = colorIndexFor(course.name, course.colorIndex, appearance.colorSeed);
      final nextIdx = (curIdx + 1) % coursePalette.length;
      final updated = course.copyWith(colorIndex: nextIdx);
      final idx = timetable.courses.indexWhere((c) => c.id == course.id);
      if (idx >= 0) {
        timetable.courses[idx] = updated;
        timetable.updatedAt = DateTime.now().millisecondsSinceEpoch;
        await store.upsertTimetable(timetable, preserveOldManual: false);
        if (context.mounted) showHitToast(context, '已切换课程卡片配色', level: BannerLevel.success);
      }
    }

    Future<void> deleteCourse() async {
      final ok = await showHitConfirm(
        context,
        title: '删除课程',
        message: '确定删除「${course.name}」吗？删除前将自动保留历史快照，随时可在课表顶部回滚。',
        confirmText: '删除',
        destructive: true,
      );
      if (!ok) return;
      timetable.courses.removeWhere((c) => c.id == course.id);
      timetable.updatedAt = DateTime.now().millisecondsSinceEpoch;
      await store.upsertTimetable(
        timetable,
        preserveOldManual: false,
        historyAction: '删除「${course.name}」',
      );
      if (context.mounted) {
        Navigator.of(context).maybePop();
      }
      if (hostContext.mounted) {
        showHitToast(hostContext, '已删除该课程', level: BannerLevel.info);
      }
    }

    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          const HitSheetGrabber(),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.name,
                      style: AppTextStyle.title2
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '第 $viewingWeek 周 · 第 ${course.beginSection}-${course.endSection()} 节',
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pStart.startLabel()} - ${pEnd.endLabel()} · ${weekdayFull[course.dayOfWeek - 1]}',
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  _ProgressRing(
                    value: progress.total > 0 ? progress.current / progress.total : 0,
                    color: accent,
                    label: progress.label,
                    trackColor: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    textColor: colorScheme.onSurface,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '课程进度',
                    style: AppTextStyle.caption2
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Badge(
                  circleText: firstGrapheme(course.teacher, fallback: '师'),
                  label: course.teacher.isNotEmpty ? course.teacher : '教师待定',
                  bg: const Color(0xFF9333EA),
                ),
              ),
              Expanded(
                child: _Badge(
                  circleText: firstGrapheme(course.classroom, fallback: '室'),
                  label: course.classroom.isNotEmpty ? course.classroom : '教室待定',
                  bg: const Color(0xFF2563EB),
                  onTap: course.classroom.isNotEmpty ? () => _navigate(context, course.classroom) : null,
                ),
              ),
              Expanded(
                child: _Badge(
                  circleText: '周',
                  label: course.weeksText().isNotEmpty ? course.weeksText() : '全学期',
                  bg: const Color(0xFF0F766E),
                ),
              ),
              Expanded(
                child: _Badge(
                  circleText: '色',
                  label: '换个配色',
                  bg: const Color(0xFFEA580C),
                  onTap: cycleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Surface(
            color: SurfaceLevel.block.colorOf(colorScheme),
            shape: AppShape.all(18),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '这节课的天气',
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      const Spacer(),
                      Text(
                        forecast?.campusName ?? cityPreset.name,
                        style: AppTextStyle.caption2
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (weather.available) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _WeatherCell(
                            title: '上课 ${weather.startHourLabel}',
                            temp: weather.startTempText,
                            detail: '${weather.startDesc} · ${weather.startUvText}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _WeatherCell(
                            title: '下课 ${weather.endHourLabel}',
                            temp: weather.endTempText,
                            detail: '${weather.endDesc} · ${weather.endPrecipText}',
                          ),
                        ),
                      ],
                    ),
                    if (weather.advice.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '💡 ${weather.advice}',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.primary),
                      ),
                    ],
                  ] else
                    GestureDetector(
                      onTap: onRetryWeather,
                      child: Text(
                        '正在获取${cityPreset.name}逐小时天气…（点击重试）',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (building != null) ...[
            const SizedBox(height: 10),
            Card(
              radius: 16,
              fill: colorScheme.primary.withValues(alpha: 0.10),
              padding: const EdgeInsets.all(12),
              onPressed: () => _navigate(context, course.classroom),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '📍 ${building.name} · ${building.campus}',
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${building.category} · 一键唤起地图步行导航',
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '去导航 >',
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.primary),
                  ),
                ],
              ),
            ),
          ],
          if (course.courseProperty.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '课程性质：${course.courseProperty}',
              style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: deleteCourse,
                  child: const Text('删除'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).maybePop();
                    if (hostContext.mounted) {
                      showAddCourseSheet(hostContext, editing: course);
                    }
                  },
                  child: const Text('编辑'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _navigate(BuildContext context, String classroom) async {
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
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.value,
    required this.color,
    required this.label,
    required this.trackColor,
    required this.textColor,
  });

  final double value;
  final Color color;
  final String label;
  final Color trackColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(52, 52),
            painter: _RingPainter(
              value: value.clamp(0.0, 1.0),
              color: color,
              trackColor: trackColor,
            ),
          ),
          Text(
            label,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.color, required this.trackColor});

  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 5) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);
    if (value <= 0) return;
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5707963267948966,
      6.283185307179586 * value,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color || oldDelegate.trackColor != trackColor;
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.circleText,
    required this.label,
    required this.bg,
    this.onTap,
  });

  final String circleText;
  final String label;
  final Color bg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final child = Column(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Text(
            circleText,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: const Color(0xFFFFFFFF)),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: child);
  }
}

class _WeatherCell extends StatelessWidget {
  const _WeatherCell({required this.title, required this.temp, required this.detail});

  final String title;
  final String temp;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: SurfaceLevel.inset.colorOf(colorScheme),
        shape: AppShape.all(14),
      ),
      child: Column(
        children: [
          Text(title, style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(temp, style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: colorScheme.onSurface)),
          const SizedBox(height: 4),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// ==================== 手动添加 / 编辑课程 ====================

Future<void> showAddCourseSheet(
  BuildContext context, {
  GradCourse? editing,
  int? initialDay,
  int? initialBegin,
  int? initialWeek,
}) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _AddCourseSheet(
      editing: editing,
      initialDay: initialDay,
      initialBegin: initialBegin,
      initialWeek: initialWeek,
      hostContext: context,
    ),
  );
}

class _AddCourseSheet extends StatefulWidget {
  const _AddCourseSheet({
    this.editing,
    this.initialDay,
    this.initialBegin,
    this.initialWeek,
    required this.hostContext,
  });

  final GradCourse? editing;
  final int? initialDay;
  final int? initialBegin;
  final int? initialWeek;
  final BuildContext hostContext;

  @override
  State<_AddCourseSheet> createState() => _AddCourseSheetState();
}

class _AddCourseSheetState extends State<_AddCourseSheet> {
  late final TextEditingController _name;
  late final TextEditingController _room;
  late final TextEditingController _teacher;
  late final TextEditingController _weeks;
  late int _day;
  late int _begin;
  late int _count;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _name = TextEditingController(text: e?.name ?? '');
    _room = TextEditingController(text: e?.classroom ?? '');
    _teacher = TextEditingController(text: e?.teacher ?? '');
    final defaultWeeks = widget.initialWeek != null ? '${widget.initialWeek}' : '1-16';
    _weeks = TextEditingController(
      text: e != null ? e.weeksText().replaceAll(RegExp(r'周$'), '') : defaultWeeks,
    );
    _day = (e?.dayOfWeek ?? widget.initialDay ?? DateTime.now().weekday).clamp(1, 7);
    _begin = (e?.beginSection ?? widget.initialBegin ?? 1).clamp(1, 12);
    _count = (e?.sectionCount ?? 2).clamp(1, 13 - _begin);
  }

  @override
  void dispose() {
    _name.dispose();
    _room.dispose();
    _teacher.dispose();
    _weeks.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showHitToast(context, '请输入课程名称', level: BannerLevel.warning);
      return;
    }
    final weeks = GradTimeUtils.parseSimpleWeeks(_weeks.text, allowOddEven: true);
    if (weeks.isEmpty) {
      showHitToast(context, '周次格式示例：1-16、1-16单 或 1,3,5-8', level: BannerLevel.warning);
      return;
    }
    final store = AppStore.instance;
    var tt = store.activeTimetable;
    if (tt == null) {
      tt = GradTimetable(
        name: '我的研究生课表',
        startTimeMs: GradTimeUtils.mondayMsOf(DateTime.now().millisecondsSinceEpoch),
        totalWeeks: 20,
      );
    }
    final day = _day.clamp(1, 7);
    final begin = _begin.clamp(1, 12);
    final count = _count.clamp(1, 13 - begin);
    final editing = widget.editing;
    if (editing != null) {
      final idx = tt.courses.indexWhere((c) => c.id == editing.id);
      if (idx >= 0) {
        tt.courses[idx] = tt.courses[idx].copyWith(
          name: name,
          classroom: _room.text.trim(),
          teacher: _teacher.text.trim(),
          dayOfWeek: day,
          beginSection: begin,
          sectionCount: count,
          weeks: weeks,
        );
      }
    } else {
      final colorIdx = tt.courses.length % coursePalette.length;
      tt.courses.add(GradCourse(
        name: name,
        classroom: _room.text.trim(),
        teacher: _teacher.text.trim(),
        dayOfWeek: day,
        beginSection: begin,
        sectionCount: count,
        weeks: weeks,
        manual: true,
        colorIndex: colorIdx,
      ));
    }
    tt.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await store.upsertTimetable(
      tt,
      preserveOldManual: false,
      historyAction: editing != null ? '编辑「$name」' : '添加「$name」',
    );
    if (!mounted) return;
    Navigator.of(context).maybePop();
    if (widget.hostContext.mounted) {
      showHitToast(widget.hostContext, '${editing != null ? '已更新课程' : '已添加课程'}：$name',
          level: BannerLevel.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final editing = widget.editing;
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(context).bottom),
        children: [
          const HitSheetGrabber(),
          const SizedBox(height: 16),
          Text(
            editing != null ? '编辑课程 / 组会' : '手动添加课程 / 个人日程',
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          if (editing == null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in const [
                  ('课题组组会', '实验室会议室', '导师'),
                  ('实验室轮班', '科研楼', ''),
                  ('图书馆自习', '一校区图书馆', ''),
                  ('导师讨论', '办公室', '导师'),
                ])
                  GestureDetector(
                    onTap: () => setState(() {
                      _name.text = preset.$1;
                      if (_room.text.isEmpty) _room.text = preset.$2;
                      if (_teacher.text.isEmpty && preset.$3.isNotEmpty) _teacher.text = preset.$3;
                    }),
                    child: HitTag(label: preset.$1, color: hitPrimaryText(context)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          HitTextField(controller: _name, hintText: '课程名称（如：课题组周会 / 矩阵分析）'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: HitTextField(controller: _room, hintText: '地点（如：正心212）')),
              const SizedBox(width: 8),
              Expanded(child: HitTextField(controller: _teacher, hintText: '教师')),
            ],
          ),
          const SizedBox(height: 14),
          Text('星期', style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                _ChoicePill(
                  label: weekdayFull[d - 1],
                  active: _day == d,
                  onTap: () => setState(() => _day = d),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Stepper(
                  label: '起始节',
                  value: _begin,
                  min: 1,
                  max: 12,
                  onChanged: (v) => setState(() {
                    _begin = v;
                    if (_begin + _count - 1 > 12) _count = 13 - _begin;
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stepper(
                  label: '节数',
                  value: _count,
                  min: 1,
                  max: 13 - _begin,
                  onChanged: (v) => setState(() => _count = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          HitTextField(controller: _weeks, hintText: '上课周次（如 1-16 或 1,3,5-10）'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _save,
                  child: Text(editing != null ? '保存修改' : '添加'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: ShapeDecoration(
          color: active ? hitPrimaryFill(context) : SurfaceLevel.block.colorOf(colorScheme),
          shape: AppShape.all(999),
        ),
        child: Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: active)
              .copyWith(color: active ? const Color(0xFFFFFFFF) : colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Surface(
      color: SurfaceLevel.card.colorOf(colorScheme),
      shape: AppShape.all(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$label $value',
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
            ),
            IconButton(
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const GlyphIcon(AppGlyphs.remove, size: 16),
            ),
            IconButton(
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const GlyphIcon(AppGlyphs.add, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 课表显示设置 ====================

Future<void> showTimetableSettingsSheet(BuildContext context) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => const _TimetableSettingsSheet(),
  );
}

class _TimetableSettingsSheet extends StatelessWidget {
  const _TimetableSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final colorScheme = context.colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final a = store.appearance;
        Future<void> update(GradAppearanceConfig next) => store.saveAppearance(next);
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 16),
                Text(
                  '课表显示与分享',
                  style: AppTextStyle.title3
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 14),
                Text('课表样式',
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: '胶囊玻璃',
                        active: a.timetableStyle == 'capsule',
                        onTap: () => update(a.copyWith(timetableStyle: 'capsule')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: '经典网格',
                        active: a.timetableStyle == 'classic',
                        onTap: () => update(a.copyWith(timetableStyle: 'classic')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _ToggleRow(
                  label: '显示上课地点',
                  value: a.showRoom,
                  onChanged: (v) => update(a.copyWith(showRoom: v)),
                ),
                _ToggleRow(
                  label: '显示任课教师',
                  value: a.showTeacher,
                  onChanged: (v) => update(a.copyWith(showTeacher: v)),
                ),
                _ToggleRow(
                  label: '已结束课程浅色显示',
                  value: a.fadePastCourses,
                  onChanged: (v) => update(a.copyWith(fadePastCourses: v)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            update(a.copyWith(colorSeed: (a.colorSeed + 1) % 10)),
                        child: const Text('换一批课程配色'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('完成'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurface),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
