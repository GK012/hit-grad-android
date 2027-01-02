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
import 'friend_timetable_page.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';

const double _periodHeight = 58;
const double _timeColumnWidth = 42;

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  int _week = 1;
  String _lastTimetableId = '';
  bool _initialized = false;
  late PageController _pageController;
  final ScrollController _scrollController = ScrollController();
  bool _showEveningJump = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _scrollController.addListener(_updateEveningJumpVisibility);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _scrollController.removeListener(_updateEveningJumpVisibility);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateEveningJumpVisibility() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final tt = AppStore.instance.activeTimetable;
    final hasEvening = tt != null &&
        tt.courses.any((c) => c.weeks.contains(_week) && c.endSection() >= 9);
    final shouldShow = hasEvening && pos.maxScrollExtent > 64 && pos.pixels <= 120;
    if (shouldShow != _showEveningJump && mounted) {
      setState(() => _showEveningJump = shouldShow);
    }
  }

  void _syncWeek(AppStore store) {
    final tt = store.activeTimetable;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cur = tt == null ? 1 : GradTimeUtils.currentWeek(tt, nowMs);
    final maxW = (tt?.totalWeeks ?? 20).clamp(1, 30);
    final clampedCur = cur.clamp(1, maxW);
    if (!_initialized || (tt?.id ?? '') != _lastTimetableId) {
      _week = clampedCur;
      _lastTimetableId = tt?.id ?? '';
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients && _pageController.page?.round() != (_week - 1)) {
          _pageController.jumpToPage(_week - 1);
        }
        _updateEveningJumpVisibility();
      });
    } else if (_week > maxW) {
      _week = maxW;
    }
  }

  void _jumpToWeek(int targetWeek, GradTimetable? tt) {
    final maxW = (tt?.totalWeeks ?? 20).clamp(1, 30);
    final target = targetWeek.clamp(1, maxW);
    if (target == _week) return;
    HapticFeedback.selectionClick();
    setState(() => _week = target);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        target - 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateEveningJumpVisibility());
  }

  Future<void> _showQuickWeekPicker(GradTimetable tt, int curWeek) async {
    HapticFeedback.selectionClick();
    final maxW = tt.totalWeeks.clamp(1, 30);
    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '快速切换周次',
                        style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.85,
                  ),
                  itemCount: maxW,
                  itemBuilder: (context, idx) {
                    final w = idx + 1;
                    final selected = w == _week;
                    final isCurrent = w == curWeek;
                    return GestureDetector(
                      onTap: () {
                        Navigator.of(ctx).maybePop();
                        _jumpToWeek(w, tt);
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: selected
                              ? hitPrimaryFill(ctx)
                              : (isCurrent
                                  ? hitPrimaryFill(ctx).withValues(alpha: 0.14)
                                  : SurfaceLevel.block.colorOf(cs)),
                          shape: AppShape.all(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '第 $w 周',
                              style: AppTextStyle.caption1.of(ctx, emphasized: selected || isCurrent).copyWith(
                                    color: selected
                                        ? const Color(0xFFFFFFFF)
                                        : (isCurrent ? hitPrimaryText(ctx) : cs.onSurface),
                                  ),
                            ),
                            if (isCurrent)
                              Text(
                                '本周',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: selected ? const Color(0xE6FFFFFF) : hitPrimaryText(ctx),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showHistorySheet(AppStore store) async {
    HapticFeedback.selectionClick();
    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
        final history = store.timetableHistory;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              28 + MediaQuery.paddingOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '课表历史快照 (${history.length})',
                        style: AppTextStyle.title3
                            .of(ctx, emphasized: true)
                            .copyWith(color: cs.onSurface),
                      ),
                    ),
                    if (history.isNotEmpty)
                      TextButton(
                        onPressed: () async {
                          await store.clearTimetableHistory();
                          if (ctx.mounted) Navigator.of(ctx).maybePop();
                          if (mounted) showHitToast(context, '已清空课表历史快照');
                        },
                        child: const Text('清空'),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '每次编辑、导入或删除课程前自动保留最近 20 个版本，支持一键无损回滚。',
                  style: AppTextStyle.caption1
                      .of(ctx)
                      .copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                if (history.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        '暂无课表历史记录',
                        style: AppTextStyle.footnote
                            .of(ctx)
                            .copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: history.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final h = history[idx];
                        final dt = DateTime.fromMillisecondsSinceEpoch(h.savedAt);
                        final timeStr =
                            '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                        return HitCard(
                          radius: 14,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          color: SurfaceLevel.block.colorOf(cs),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${h.action} · ${h.snapshot.courses.length} 门课',
                                      style: AppTextStyle.footnote
                                          .of(ctx, emphasized: true)
                                          .copyWith(color: cs.onSurface),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${h.timetableName} · $timeStr',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyle.caption2
                                          .of(ctx)
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  final ok = await store.restoreTimetableHistory(h.id);
                                  if (ctx.mounted) Navigator.of(ctx).maybePop();
                                  if (mounted && ok) {
                                    showHitToast(
                                      context,
                                      '已回滚到 $timeStr 版本（当前状态已自动备份）',
                                      level: BannerLevel.success,
                                    );
                                  }
                                },
                                child: const Text('恢复'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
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
        final maxWeeks = (tt?.totalWeeks ?? 20).clamp(1, 30);
        final coursesInWeek = tt == null
            ? <GradCourse>[]
            : tt.courses.where((c) => c.weeks.contains(_week)).toList();

        WidgetsBinding.instance.addPostFrameCallback((_) => _updateEveningJumpVisibility());

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '课表',
            actions: [
              IconButton(
                tooltip: '课表历史快照与回滚',
                onPressed: () => _showHistorySheet(store),
                icon: const GlyphIcon(AppGlyphs.refresh),
              ),
              IconButton(
                tooltip: '好友课表与共同空闲',
                onPressed: () => pushHitPage<void>(context, const FriendTimetablePage()),
                icon: const GlyphIcon(AppGlyphs.connections),
              ),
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
          body: Stack(
            children: [
              ListView(
                controller: _scrollController,
                padding: EdgeInsets.fromLTRB(
                  12,
                  topInset + 4,
                  12,
                  NavigationDock.insetOf(context) + 24,
                ),
                children: [
                  // 顶部周次选择与分组操作栏（对齐 Apple HIG）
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
                                  GestureDetector(
                                    onTap: tt != null ? () => _showQuickWeekPicker(tt, curWeek) : null,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '第 $_week 周',
                                          style: AppTextStyle.title2
                                              .of(context, emphasized: true)
                                              .copyWith(color: colorScheme.onSurface),
                                        ),
                                        if (tt != null)
                                          Text(
                                            ' ▾',
                                            style: AppTextStyle.footnote
                                                .of(context)
                                                .copyWith(color: colorScheme.onSurfaceVariant),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  if (tt != null)
                                    HitTag(label: '${coursesInWeek.length} 门', color: hitPrimaryText(context)),
                                  if (tt != null && curWeek > 0 && _week != curWeek) ...[
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () => _jumpToWeek(curWeek, tt),
                                      child: HitTag(label: '回本周', color: hitPrimaryText(context)),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tt == null
                                    ? '未导入课表 · 下午13:45 / 晚18:30'
                                    : '${tt.name} · 下午13:45 / 晚18:30',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        // 统一分组切周胶囊 (< | >)
                        Container(
                          decoration: ShapeDecoration(
                            color: SurfaceLevel.card.colorOf(colorScheme),
                            shape: AppShape.all(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: '上一周',
                                onPressed: _week > 1 ? () => _jumpToWeek(_week - 1, tt) : null,
                                icon: const GlyphIcon(AppGlyphs.chevronBack, size: 16),
                              ),
                              Container(
                                width: 0.7,
                                height: 16,
                                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                              ),
                              IconButton(
                                tooltip: '下一周',
                                onPressed: tt != null && _week < maxWeeks ? () => _jumpToWeek(_week + 1, tt) : null,
                                icon: const GlyphIcon(AppGlyphs.chevronForward, size: 16),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: '课表样式设置',
                          onPressed: () => showTimetableSettingsSheet(context),
                          icon: const GlyphIcon(AppGlyphs.filter, size: 18),
                        ),
                        const SizedBox(width: 4),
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
                    SizedBox(
                      height: 12 * _periodHeight +
                          (MediaQuery.textScalerOf(context).scale(14) * 3.6 + 22).clamp(58.0, 96.0),
                      child: PageView.builder(
                        controller: _pageController,
                        physics: const BouncingScrollPhysics(),
                        itemCount: maxWeeks,
                        onPageChanged: (idx) {
                          final target = idx + 1;
                          if (target != _week) {
                            HapticFeedback.selectionClick();
                            setState(() => _week = target);
                            WidgetsBinding.instance.addPostFrameCallback((_) => _updateEveningJumpVisibility());
                          }
                        },
                        itemBuilder: (context, idx) {
                          final w = idx + 1;
                          return Column(
                            children: [
                              _WeekHeader(
                                week: w,
                                timetable: tt,
                                isCurrentWeek: w == curWeek,
                                today: now,
                              ),
                              const SizedBox(height: 6),
                              _WeekGrid(
                                timetable: tt,
                                week: w,
                                appearance: appearance,
                                colorScheme: colorScheme,
                                now: now,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),

              // 悬浮液态玻璃「晚间有课」快速跳转胶囊
              if (_showEveningJump)
                Positioned(
                  right: 18,
                  bottom: NavigationDock.insetOf(context) + 14,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _scrollController.animateTo(
                        _scrollController.position.maxScrollExtent,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    child: GlassPill(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Text(
                        '▾ 晚间有课',
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: hitPrimaryText(context)),
                      ),
                    ),
                  ),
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
          GlyphIcon(AppGlyphs.computer, size: 36, color: hitPrimaryText(context)),
          const SizedBox(height: 10),
          Text(
            '还没有课表',
            style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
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
              Expanded(child: FilledButton(onPressed: onImport, child: const Text('导入教务课表'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: onAdd, child: const Text('+ 手动添加'))),
            ],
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
                      color: isToday ? hitPrimaryFill(context).withValues(alpha: 0.16) : const Color(0x00000000),
                      shape: AppShape.all(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          weekdayShort[day - 1],
                          style: AppTextStyle.caption1.of(context, emphasized: isToday).copyWith(
                                color: isToday ? hitPrimaryText(context) : colorScheme.onSurface,
                                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                              ),
                        ),
                        if (date != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            '${date.month}/${date.day}',
                            style: AppTextStyle.caption2.of(context).copyWith(
                                  fontSize: 9.5,
                                  color: isToday ? hitPrimaryText(context) : colorScheme.onSurfaceVariant,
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
          // 简洁 2 行左侧节次时间列（11.5pt 节次 + 9.5pt 开始时间，去除 7pt 蚂蚁字）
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
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: (p.index == 1 || p.index == 5 || p.index == 9)
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: (p.index == 1 || p.index == 5 || p.index == 9)
                                ? hitPrimaryText(context)
                                : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.startLabel(),
                          style: TextStyle(
                            fontSize: 9.5,
                            height: 1.1,
                            color: (p.index == 5 || p.index == 9)
                                ? hitPrimaryText(context)
                                : colorScheme.onSurfaceVariant,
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
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onLongPressStart: (details) {
                          final tappedPeriod =
                              (details.localPosition.dy / _periodHeight).floor().clamp(0, 11) + 1;
                          HapticFeedback.mediumImpact();
                          showAddCourseSheet(
                            context,
                            initialDay: day,
                            initialBegin: tappedPeriod,
                            initialWeek: week,
                          );
                        },
                      ),
                    ),
                    if (classic)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _GridPainter(
                              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                              slotHeight: _periodHeight,
                            ),
                          ),
                        ),
                      ),
                    for (final course in timetable.courses.where(
                        (c) => c.dayOfWeek == day && c.weeks.contains(week)))
                      Positioned(
                        left: classic ? 1.5 : 2,
                        right: classic ? 1.5 : 2,
                        top: (course.beginSection.clamp(1, 12) - 1) * _periodHeight + 2,
                        height: (course.sectionCount
                                    .clamp(1, 13 - course.beginSection.clamp(1, 12)) *
                                _periodHeight -
                            4)
                            .clamp(24.0, 12 * _periodHeight),
                        child: Opacity(
                          opacity: _isCourseFinished(course) ? 0.78 : 1.0,
                          child: _CourseBlock(
                            course: course,
                            appearance: appearance,
                            classic: classic,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              showCourseDetail(context, course, viewingWeek: week);
                            },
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
    final dark = isDarkContext(context);
    final color = courseColorOf(course.name, course.colorIndex, appearance.colorSeed);
    final capsule = capsuleStyleOf(course.name, course.colorIndex, appearance.colorSeed, dark);
    final pastel = appearance.paletteStyle == 'pastel';
    final titleColor = classic ? const Color(0xFFFFFFFF) : (pastel ? capsule.titleColor : const Color(0xFFFFFFFF));
    final subColor = classic
        ? const Color(0xFFE6F0FF)
        : (pastel ? capsule.subColor : const Color(0xFFE8F1FF));
    final stripeColor = classic ? const Color(0xCCFFFFFF) : (pastel ? capsule.accent : const Color(0xCCFFFFFF));

    final radius = classic ? 8.0 : 11.0;

    final decoration = classic
        ? ShapeDecoration(color: color, shape: AppShape.all(radius))
        : ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: pastel
                  ? [capsule.bgTop, capsule.bgBottom]
                  : [color.withValues(alpha: 0.94), color.withValues(alpha: 0.78)],
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
              side: BorderSide(
                color: pastel ? capsule.border.withValues(alpha: dark ? 0.65 : 0.75) : color.withValues(alpha: 0.4),
                width: 0.8,
              ),
            ),
          );

    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: decoration,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Apple Calendar 风格 3dp 左侧竖色条
              Container(width: 3, color: stripeColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 5, 4, 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.name,
                        textAlign: TextAlign.start,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.18,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      if (appearance.showRoom && course.classroom.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          course.classroom,
                          textAlign: TextAlign.start,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            height: 1.15,
                            color: subColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (appearance.showTeacher && course.teacher.isNotEmpty) ...[
                        const SizedBox(height: 1.5),
                        Text(
                          course.teacher,
                          textAlign: TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9, height: 1.1, color: subColor),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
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
