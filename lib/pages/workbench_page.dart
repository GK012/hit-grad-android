import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/eas_config.dart';
import '../services/eas_service.dart';
import '../services/storage.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/import_export_sheet.dart';
import '../widgets/v2_sheets.dart';
import 'campus_card_page.dart';
import 'campus_contacts_page.dart';
import 'campus_library_page.dart';
import 'exam_task_page.dart';
import 'friend_timetable_page.dart';
import 'grade_page.dart';
import 'import_timetable_page.dart';
import 'login_page.dart';
import 'notice_portal_page.dart';
import 'people_search_page.dart';
import 'rain_classroom_page.dart';
import 'research_hub_page.dart';
import 'web_browser_page.dart';

class WorkbenchPage extends StatelessWidget {
  const WorkbenchPage({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  Future<void> _enableDemoMode(BuildContext context) async {
    final ok = await showHitConfirm(
      context,
      title: '启用本地示例数据体验',
      message: '将在设备本地加载虚构的研究生示例课表、示例成绩、科研台账、待办与考试数据，不连接学校服务器、不收集任何个人信息。随时可在“我的”中退出。',
      confirmText: '立即体验',
    );
    if (!ok || !context.mounted) return;
    await AppStore.instance.enableDemoMode();
    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(AppStore.instance.profile);
    await HitWeatherService.fetchCityWeather(cityKey, demoMode: true, forceRefresh: true);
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
        final profile = store.profile;
        final hub = store.researchHub;
        final isRemote = ResearchHubHelper.isRemoteBase(profile.baseId);
        final baseOpt = ResearchHubHelper.baseOption(profile.baseId);
        final doneMs = hub.milestones.where((m) => m.status == 'done').length;
        final totalMs = hub.milestones.length;
        final heroSum = ResearchHubHelper.buildHeroSummary(hub, profile);
        final cardSnap = store.cardSnapshot;
        final creditGoal = store.appearance.creditGoal.clamp(1.0, 200.0);
        final displayName = store.appearance.nickname.trim().isNotEmpty
            ? store.appearance.nickname.trim()
            : (session?.studentName.isNotEmpty == true ? session!.studentName : '本部研究生');

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '工作台',
            actions: [
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onOpenTab(4);
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: HitTag(
                    label: '${ResearchHubHelper.profileBadgeText(profile)} ›',
                    color: hitPrimaryText(context),
                  ),
                ),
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
              // 1. 账号与双会话状态卡片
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
                          decoration: BoxDecoration(color: hitPrimaryFill(context), shape: BoxShape.circle),
                          child: Text(
                            firstGrapheme(displayName),
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: const Color(0xFFFFFFFF)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loggedIn ? displayName : '未登录本部研究生教务',
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                loggedIn
                                    ? '学号：${session.studentId.isNotEmpty ? session.studentId : '已连接'} · 哈尔滨工业大学（本部）'
                                    : '使用哈工大统一身份认证一键同步课表与成绩',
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
                            HitTag(label: '本地示例体验模式（离线模拟数据）', color: hitPrimaryText(context))
                          else ...[
                            const HitTag(label: '研究生系统已连接', color: hitGreen),
                            HitTag(
                              label: session.hasGcourseSession() ? '课表成绩通道已就绪' : '导课表时自动连接',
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

              // v2.0 快捷双卡：全局速搜 + 校车倒计时与空教室
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showSpotlightSearchSheet(context, onOpenTab: onOpenTab);
                      },
                      child: HitCard(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            GlyphIcon(AppGlyphs.search, size: 18, color: hitPrimaryText(context)),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '全局速搜',
                                    style: AppTextStyle.footnote
                                        .of(context, emphasized: true)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                  Text(
                                    '课程/通知/办事/导师',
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
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showShuttleAndRoomsSheet(context);
                      },
                      child: HitCard(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            const GlyphIcon(AppGlyphs.clock, size: 18, color: hitGreen),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '校车与空教室',
                                    style: AppTextStyle.footnote
                                        .of(context, emphasized: true)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                  Text(
                                    '一二校区倒计时',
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
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2. 置顶重点 Bento：硕博培养与科研台账（48dp 进度环 + 4 个子模块直达胶囊）
              HitCard(
                onPressed: () => pushHitPage<void>(context, const ResearchHubPage()),
                padding: const EdgeInsets.all(16),
                radius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _MiniRing(
                          value: totalMs > 0 ? (doneMs / totalMs).clamp(0.0, 1.0) : 0,
                          label: '$doneMs/$totalMs',
                          color: doneMs == totalMs && totalMs > 0 ? hitGreen : hitIndigo,
                          trackColor: colorScheme.outlineVariant.withValues(alpha: 0.4),
                          textColor: colorScheme.onSurface,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '硕博培养与科研台账',
                                      style: AppTextStyle.subheadline
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                  ),
                                  if (heroSum.hasFocus)
                                    HitTag(
                                      label: heroSum.countdownText,
                                      color: heroSum.isUrgent ? colorScheme.error : hitAmber,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '报告 ${hub.talks.length}/${profile.talkTarget} · 成果 ${hub.outputs.length} · 实践 ${hub.practiceLogs.length}',
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final seg in const [
                          (0, '培养轴'),
                          (1, '报告打卡'),
                          (2, '成果DDL'),
                          (3, '实践报销'),
                        ]) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                pushHitPage<void>(context, ResearchHubPage(initialTab: seg.$1));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                alignment: Alignment.center,
                                decoration: ShapeDecoration(
                                  color: SurfaceLevel.block.colorOf(colorScheme),
                                  shape: AppShape.all(10),
                                ),
                                child: Text(
                                  seg.$2,
                                  style: AppTextStyle.caption2
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                              ),
                            ),
                          ),
                          if (seg.$1 < 3) const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // 异地基地科研直连卡片（常驻非哈尔滨本部时自动展示）
              if (isRemote) ...[
                const SizedBox(height: 12),
                HitCard(
                  padding: const EdgeInsets.all(14),
                  radius: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '异地基地与科研直连 · ${ResearchHubHelper.baseLabel(profile)}',
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: hitPrimaryText(context)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final item in [
                            ('深信服 ivpn', 'https://ivpn.hit.edu.cn/'),
                            ('财务查补贴', hitCwcUrl),
                            ('分析测试', 'https://fxcs.hit.edu.cn/'),
                            ('基地官网', baseOpt.officialUrl),
                          ]) ...[
                            Expanded(
                              child: GestureDetector(
                                onTap: () => openInAppBrowser(context, item.$1, item.$2),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: ShapeDecoration(
                                    color: SurfaceLevel.block.colorOf(colorScheme),
                                    shape: AppShape.all(10),
                                  ),
                                  child: Text(
                                    item.$1,
                                    style: AppTextStyle.caption2
                                        .of(context, emphasized: true)
                                        .copyWith(color: colorScheme.onSurface),
                                  ),
                                ),
                              ),
                            ),
                            if (item.$1 != '基地官网') const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              // Section 1: 校园生活（或异地基地视角下的本部校园与文献服务）
              SectionHeader(title: isRemote ? '本部校园与文献服务' : '校园生活'),
              HitCard(
                onPressed: () => pushHitPage<void>(context, const CampusCardPage()),
                padding: const EdgeInsets.all(14),
                radius: 20,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Color(0xFFD97706), shape: BoxShape.circle),
                      child: const GlyphIcon(AppGlyphs.exchanges, size: 19, color: Color(0xFFFFFFFF)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '本部校园卡',
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cardSnap != null
                                ? '余额 ¥${cardSnap.balance.amount}'
                                    '${cardSnap.spending != null ? ' · 今日 ¥${cardSnap.spending!.today} · 本月 ¥${cardSnap.spending!.month}' : ''}'
                                : '直连本部校园门户查询余额、7 天趋势与本地账本',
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
                      title: '本部图书馆',
                      subtitle: '开馆时间 · OPAC · 公告',
                      icon: AppGlyphs.profiles,
                      color: const Color(0xFF0F766E),
                      onTap: () => pushHitPage<void>(context, const CampusLibraryPage()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BentoAction(
                      title: '好友课表',
                      subtitle: 'HITA1 共同空闲找空档',
                      icon: AppGlyphs.connections,
                      color: const Color(0xFF0284C7),
                      onTap: () => pushHitPage<void>(context, const FriendTimetablePage()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _BentoAction(
                      title: '校内办事查',
                      subtitle: '24 部门 · 213 处室直拨',
                      icon: AppGlyphs.search,
                      color: const Color(0xFF7C3AED),
                      onTap: () => pushHitPage<void>(context, const CampusContactsPage()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BentoAction(
                      title: '长江雨课堂',
                      subtitle: '课件与作业 DDL 自动同步',
                      icon: AppGlyphs.resources,
                      color: const Color(0xFF059669),
                      onTap: () => pushHitPage<void>(context, const RainClassroomPage()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              HitCard(
                padding: const EdgeInsets.all(14),
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '空教室 & 本部楼宇定位',
                            style: AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => openInAppBrowser(context, '本部场地课表', GradEasUrls.gcourseClassroomPage),
                          child: Text(
                            '场地课表 ›',
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: hitPrimaryText(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final name in const ['正心楼', '诚意楼', '致知楼', '格物楼']) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _navigateBuilding(context, name),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                alignment: Alignment.center,
                                decoration: ShapeDecoration(
                                  color: SurfaceLevel.block.colorOf(colorScheme),
                                  shape: AppShape.all(12),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    GlyphIcon(AppGlyphs.target, size: 12, color: hitPrimaryText(context)),
                                    const SizedBox(width: 3),
                                    Text(
                                      name,
                                      style: AppTextStyle.caption2
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (name != '格物楼') const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Section 2: 学术与教务
              const SectionHeader(title: '学术与教务'),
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
                                  value: (summary.totalCredits / creditGoal).clamp(0.0, 1.0),
                                  label: summary.weightedGpa > 0
                                      ? summary.weightedGpa.toStringAsFixed(2)
                                      : '--',
                                  color: hitPrimaryText(context),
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
                                        '目标 ${creditGoal.toStringAsFixed(0)} 学分',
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
                                  ? '已记录 ${summary.totalCourses} 门 · 加权 ${summary.weightedAvg.toStringAsFixed(1)}'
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
                                        GlyphIcon(AppGlyphs.sparkle, size: 17, color: hitPrimaryText(context)),
                                        const SizedBox(height: 4),
                                        Text(
                                          '智能速记',
                                          style: AppTextStyle.caption1
                                              .of(context, emphasized: true)
                                              .copyWith(color: hitPrimaryText(context)),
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

              // 查人员 + 常用官方入口
              HitCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _ActionRow(
                      title: '校内人员与导师检索（AI 总结分析）',
                      subtitle: '公开教师主页检索、研究方向提炼与背景动态尽调',
                      onTap: () => pushHitPage<void>(context, const PeopleSearchPage()),
                    ),
                    const HitDivider(indent: 14),
                    _ActionRow(
                      title: '研究生常用官方入口',
                      subtitle: '图书馆、教师主页、财务处、邮箱、VPN 等直达',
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
      width: 52,
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(52, 52),
            painter: _MiniRingPainter(value: value, color: color, trackColor: trackColor),
          ),
          Text(
            label,
            style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(color: textColor),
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
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..color = trackColor,
    );
    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5707963267948966,
      6.283185307179586 * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_MiniRingPainter old) =>
      old.value != value || old.color != color || old.trackColor != trackColor;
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
