import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/eas_config.dart';
import '../services/eas_service.dart';
import '../services/storage.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/import_export_sheet.dart';
import 'campus_card_page.dart';
import 'exam_task_page.dart';
import 'grade_page.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';
import 'notice_portal_page.dart';
import 'people_search_page.dart';
import 'research_hub_page.dart';
import 'web_browser_page.dart';

class WorkbenchPage extends StatelessWidget {
  const WorkbenchPage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  Future<void> _enableDemoMode(BuildContext context) async {
    final ok = await showHitConfirm(
      context,
      title: '启用本地示例数据体验',
      message: '将在设备本地加载虚构的研究生示例课表、示例成绩、科研待办与考试数据，不连接学校服务器、不收集任何个人信息。随时可在“我的”中退出。',
      confirmText: '立即体验',
    );
    if (!ok || !context.mounted) return;
    await AppStore.instance.enableDemoMode();
    await HitWeatherService.fetchHarbinCampusWeather(demoMode: true, forceRefresh: true);
    if (context.mounted) {
      showHitToast(context, '已载入本地示例数据，可完整体验全部功能', level: BannerLevel.success);
      onOpenTab(1);
    }
  }

  Future<void> _navigateBuilding(BuildContext context, String name) async {
    final building = HitCampusMap.matchBuilding(name);
    if (building == null) {
      showHitToast(context, '暂未匹配到该教学楼坐标', level: BannerLevel.warning);
      return;
    }
    final ok = await HitCampusMap.openNavigation(building, name);
    if (!ok && context.mounted) showHitToast(context, '无法打开地图应用', level: BannerLevel.warning);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final session = store.session;
        final loggedIn = session != null && session.isLoggedIn();
        final demo = session?.demoMode == true;
        final grades = store.gradesCache?.items ?? [];
        final summary = GradEasService.computeGradeSummary(grades);
        final exams = store.exams;
        final tasks = store.tasks;
        final unfinished = tasks.where((t) => !t.completed).length;
        final firstExam = exams.isNotEmpty ? exams.first : null;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '工作台',
            actions: [
              IconButton(
                tooltip: loggedIn && !demo ? '刷新教务会话' : '登录教务',
                onPressed: () => pushHitPage<void>(context, const GradLoginPage()),
                icon: const GlyphIcon(AppGlyphs.refresh),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
            children: [
              // 账号与双会话状态卡片
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: colorScheme.primary, shape: BoxShape.circle),
                          child: Text(
                            (session?.studentName.isNotEmpty == true
                                    ? session!.studentName.substring(0, 1)
                                    : '研'),
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onPrimary),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loggedIn
                                    ? (session.studentName.isNotEmpty ? session.studentName : '本部研究生')
                                    : '未登录本部研究生教务',
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                loggedIn
                                    ? '学号：${session.studentId.isNotEmpty ? session.studentId : '已连接'} · 哈尔滨工业大学（本部）'
                                    : '支持统一认证 + VPN 自动桥接研究生课程系统',
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        FilledButton(
                          onPressed: () => pushHitPage<void>(context, const GradLoginPage()),
                          child: Text(loggedIn && !demo ? '刷新' : '登录'),
                        ),
                      ],
                    ),
                    if (loggedIn) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (demo)
                            HitTag(label: '本地示例体验模式（离线合成数据）', color: colorScheme.primary)
                          else ...[
                            const HitTag(label: 'yjsgl: 已连接', color: hitGreen),
                            HitTag(
                              label: session.hasGcourseSession() ? 'gcourse: 已打通' : 'gcourse: 导入时自动桥接',
                              color: session.hasGcourseSession() ? hitGreen : hitAmber,
                            ),
                          ],
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => _enableDemoMode(context),
                          child: const Text('无学号？使用本地示例数据体验'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Bento Row 1：学分与 GPA + 考试/待办/智能速记
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Card(
                        onPressed: () => pushHitPage<void>(context, const GradePage()),
                        radius: 22,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '学分与 GPA',
                                    style: AppTextStyle.subheadline
                                        .of(context, emphasized: true)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                ),
                                GlyphIcon(AppGlyphs.chevronForward, size: 14, color: colorScheme.onSurfaceVariant),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _MiniRing(
                                  value: (summary.totalCredits / 32).clamp(0.0, 1.0),
                                  label: summary.weightedGpa > 0
                                      ? summary.weightedGpa.toStringAsFixed(2)
                                      : '--',
                                  color: colorScheme.primary,
                                  trackColor: colorScheme.outlineVariant.withValues(alpha: 0.4),
                                  textColor: colorScheme.onSurface,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${summary.totalCredits.toStringAsFixed(1)} 学分',
                                        style: AppTextStyle.title3
                                            .of(context, emphasized: true)
                                            .copyWith(color: colorScheme.onSurface),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        summary.weightedAvg > 0
                                            ? '加权 ${summary.weightedAvg.toStringAsFixed(1)}'
                                            : '点击查成绩',
                                        style: AppTextStyle.caption1
                                            .of(context)
                                            .copyWith(color: colorScheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            const SizedBox(height: 10),
                            Text(
                              summary.totalCourses > 0
                                  ? '已记录 ${summary.totalCourses} 门成绩'
                                  : '同步教务后自动计算 4.0 绩点',
                              style: AppTextStyle.caption2
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          Card(
                            onPressed: () => pushHitPage<void>(context, const ExamTaskPage(initialSegment: 1)),
                            radius: 20,
                            padding: const EdgeInsets.all(12),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 74),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '考试',
                                          style: AppTextStyle.footnote
                                              .of(context, emphasized: true)
                                              .copyWith(color: hitAmber),
                                        ),
                                      ),
                                      Text(
                                        '${exams.length} 场',
                                        style: AppTextStyle.caption1
                                            .of(context)
                                            .copyWith(color: colorScheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    firstExam != null ? firstExam.courseName : '本学期暂无登记考试',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    firstExam != null
                                        ? [firstExam.dateText, firstExam.location]
                                            .where((s) => s.isNotEmpty)
                                            .join(' · ')
                                        : '支持粘贴通知智能登记',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.caption2
                                        .of(context)
                                        .copyWith(color: colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Card(
                                  onPressed: () => pushHitPage<void>(context, const ExamTaskPage()),
                                  radius: 18,
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: 68),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '$unfinished/${tasks.length}',
                                          style: AppTextStyle.subheadline
                                              .of(context, emphasized: true)
                                              .copyWith(color: hitGreen),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '待办',
                                          style: AppTextStyle.caption1
                                              .of(context)
                                              .copyWith(color: colorScheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Card(
                                  onPressed: () =>
                                      pushHitPage<void>(context, const ExamTaskPage(openSmart: true)),
                                  radius: 18,
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: 68),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Text('✨', style: TextStyle(fontSize: 15)),
                                        const SizedBox(height: 2),
                                        Text(
                                          '智能速记',
                                          style: AppTextStyle.caption1
                                              .of(context, emphasized: true)
                                              .copyWith(color: colorScheme.primary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Bento Row 1.5：科研培养中枢 + 查人员 + 校园卡
              Builder(builder: (context) {
                final hub = store.researchHub;
                final doneMilestones = hub.milestones.where((m) => m.completed).length;
                final totalMilestones = hub.milestones.length;
                return Column(
                  children: [
                    Card(
                      onPressed: () => pushHitPage<void>(context, const ResearchHubPage()),
                      radius: 20,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: Color(0xFF5B5CE6),
                              shape: BoxShape.circle,
                            ),
                            child: const GlyphIcon(
                              AppGlyphs.profiles,
                              size: 20,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '学术与科研培养中枢',
                                  style: AppTextStyle.subheadline
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${hub.trackTitle} · 里程碑 $doneMilestones/$totalMilestones · 成果 ${hub.outputs.length} 项',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle.caption1
                                      .of(context)
                                      .copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          GlyphIcon(AppGlyphs.chevronForward, size: 16, color: colorScheme.onSurfaceVariant),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _BentoAction(
                            title: '查人员 + AI',
                            subtitle: '官方公开检索与分析',
                            icon: AppGlyphs.connections,
                            color: const Color(0xFF0284C7),
                            onTap: () => pushHitPage<void>(context, const PeopleSearchPage()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _BentoAction(
                            title: '校园卡服务',
                            subtitle: '官方一卡通与卡务指南',
                            icon: AppGlyphs.exchanges,
                            color: const Color(0xFFD97706),
                            onTap: () => pushHitPage<void>(context, const CampusCardPage()),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
              const SizedBox(height: 12),

              // Bento Row 2：空教室 & 本部楼宇定位
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '空教室 & 本部楼宇定位',
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => openInAppBrowser(context, '本部场地课表', GradEasUrls.gcourseClassroomPage),
                          child: Text(
                            '场地课表 >',
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in const ['正心楼', '诚意楼', '致知楼', '格物楼'])
                          GestureDetector(
                            onTap: () => _navigateBuilding(context, name),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: ShapeDecoration(
                                color: SurfaceLevel.block.colorOf(colorScheme),
                                shape: AppShape.all(12),
                              ),
                              child: Text(
                                '📍 $name',
                                style: AppTextStyle.caption1
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Bento Row 3：课表导入
              Row(
                children: [
                  Expanded(
                    child: _BentoAction(
                      title: '导入教务课表',
                      subtitle: '同步 yjsgl / gcourse',
                      icon: AppGlyphs.sync,
                      color: const Color(0xFF0A4DA2),
                      onTap: () {
                        final s = store.session;
                        pushHitPage<void>(
                          context,
                          (s != null && s.isLoggedIn()) ? const ImportTimetablePage() : const GradLoginPage(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BentoAction(
                      title: '导入 ICS 课表',
                      subtitle: '粘贴标准 .ics 文本',
                      icon: AppGlyphs.importFile,
                      color: const Color(0xFF0F766E),
                      onTap: () => showImportTextSheet(context, mode: 'ics'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 校园资讯与常用入口
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _ActionRow(
                      title: '研究生院与校内通知',
                      subtitle: '哈工大研究生院、今日哈工大公告',
                      onTap: () => pushHitPage<void>(context, const NoticePortalPage(initialTab: 0)),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '研究生常用入口',
                      subtitle: '图书馆、教师主页、邮箱、VPN 等直达',
                      onTap: () => pushHitPage<void>(context, const NoticePortalPage(initialTab: 1)),
                    ),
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

class _MiniRing extends StatelessWidget {
  const _MiniRing({
    required this.value,
    required this.label,
    required this.color,
    required this.trackColor,
    required this.textColor,
  });

  final double value;
  final String label;
  final Color color;
  final Color trackColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(56, 56),
            painter: _MiniRingPainter(value: value, color: color, trackColor: trackColor),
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

class _MiniRingPainter extends CustomPainter {
  const _MiniRingPainter({required this.value, required this.color, required this.trackColor});

  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 6) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);
    if (value <= 0) return;
    final progress = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5707963267948966,
      6.283185307179586 * value.clamp(0.0, 1.0),
      false,
      progress,
    );
  }

  @override
  bool shouldRepaint(_MiniRingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color || oldDelegate.trackColor != trackColor;
}

class _BentoAction extends StatelessWidget {
  const _BentoAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Glyph icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 18,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: GlyphIcon(icon, size: 18, color: const Color(0xFFFFFFFF)),
          ),
          const SizedBox(width: 10),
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.caption2
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          GlyphIcon(AppGlyphs.chevronForward, size: 16, color: colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
