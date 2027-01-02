import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../pages/campus_contacts_page.dart';
import '../pages/login_page.dart';
import '../pages/people_search_page.dart';
import '../pages/web_browser_page.dart';
import '../services/campus_link_engine.dart';
import '../services/campus_map.dart';
import '../services/contacts_service.dart';
import '../services/eas_config.dart';
import '../services/storage.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'common.dart';
import 'course_sheet.dart';

const List<String> _kSpotlightTags = ['正心楼', '报销', '奖学金', '图书馆', '开题', '二区主楼'];
const List<String> _kStudyBuildings = ['正心楼', '致知楼', '诚意楼', '格物楼', '理学楼', '二校区主楼'];

/// v2.0 首次启动 2 步新手引导向导。
Future<void> showOnboardingWizardSheet(
  BuildContext context, {
  required ValueChanged<int> onOpenTab,
}) async {
  final store = AppStore.instance;
  var step = 0;
  var selectedTrack = store.profile.track;
  var selectedBase = store.profile.baseId;

  Future<void> applyProfile() async {
    final next = store.profile.copyWith(
      track: selectedTrack,
      baseId: selectedBase,
      talkTarget: ResearchHubHelper.recommendedTalkTarget(selectedTrack),
      configured: true,
    );
    await store.saveProfile(next);
    final recCredits = ResearchHubHelper.recommendedCreditGoal(selectedTrack).toDouble();
    await store.saveAppearance(store.appearance.copyWith(creditGoal: recCredits));
    final recSources = ResearchHubHelper.recommendedMarketSourceIds(next);
    final recKws = ResearchHubHelper.recommendedRadarKeywords(next);
    final mCfg = store.marketConfig;
    mCfg.enabledSourceIds = {...mCfg.enabledSourceIds, ...recSources}.toList();
    mCfg.watchKeywords = {...mCfg.watchKeywords, ...recKws}.toList();
    await store.saveMarketConfig(mCfg);

    final hub = store.researchHub;
    if (!hub.milestones.any((m) => m.status != 'todo') && hub.initializedTrack != selectedTrack) {
      hub.initializedTrack = selectedTrack;
      hub.milestones = ResearchHubHelper.defaultMilestonesForTrack(selectedTrack);
      await store.saveResearchHub(hub);
    }
    final cityKey = ResearchHubHelper.effectiveWeatherCityKey(next);
    HitWeatherService.fetchCityWeather(cityKey, demoMode: store.session?.demoMode == true, forceRefresh: true);
  }

  await showSheet<void>(
    context: context,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final cs = sheetCtx.colorScheme;
        final tmpProfile = GradProfileConfig(track: selectedTrack, baseId: selectedBase);
        final recCredits = ResearchHubHelper.recommendedCreditGoal(selectedTrack);
        final recTalks = ResearchHubHelper.recommendedTalkTarget(selectedTrack);
        final baseName = ResearchHubHelper.baseLabel(tmpProfile);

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
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: hitPrimaryFill(sheetCtx),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: step >= 1 ? hitPrimaryFill(sheetCtx) : cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (step == 0) ...[
                  Text(
                    '欢迎使用工大研助手 2.0',
                    style: AppTextStyle.title3.of(sheetCtx, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '10 秒选好培养类型与常驻校区，自动配好学分目标、推荐官网源和天气',
                    style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Text('1. 培养类型', style: AppTextStyle.footnote.of(sheetCtx, emphasized: true)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: gradTrackOptions.map((opt) {
                      final active = selectedTrack == opt.id;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => selectedTrack = opt.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? hitPrimaryFill(sheetCtx) : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            opt.label,
                            style: AppTextStyle.footnote.of(sheetCtx, emphasized: active).copyWith(
                                  color: active ? const Color(0xFFFFFFFF) : cs.onSurface,
                                ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text('2. 常驻校区 / 异地研究院', style: AppTextStyle.footnote.of(sheetCtx, emphasized: true)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: gradBaseOptions.map((opt) {
                      final active = selectedBase == opt.id;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => selectedBase = opt.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? hitPrimaryFill(sheetCtx) : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            opt.shortLabel,
                            style: AppTextStyle.footnote.of(sheetCtx, emphasized: active).copyWith(
                                  color: active ? const Color(0xFFFFFFFF) : cs.onSurface,
                                ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '已为你自动匹配：$baseName天气 · $recCredits 学分目标 · $recTalks 次学术报告',
                      style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: hitPrimaryText(sheetCtx)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setSheetState(() => step = 1);
                      },
                      child: const Text('下一步'),
                    ),
                  ),
                ] else ...[
                  Text(
                    '选择你的开始方式',
                    style: AppTextStyle.title3.of(sheetCtx, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '全部数据保存在本机，无第三方服务器。也可以先载入本地示例课表体验完整功能！',
                    style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        Navigator.of(sheetCtx).maybePop();
                        await applyProfile();
                        if (context.mounted) {
                          pushHitPage<void>(context, const GradLoginPage());
                        }
                      },
                      child: const Text('登录哈工大统一认证并导入课表（推荐）'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.of(sheetCtx).maybePop();
                        await applyProfile();
                        await store.enableDemoMode();
                        if (context.mounted) {
                          showHitToast(context, '已载入本地示例数据，可完整体验全部功能', level: BannerLevel.success);
                          onOpenTab(1);
                        }
                      },
                      child: const Text('先载入本地示例课表逛逛（免登录）'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => setSheetState(() => step = 0),
                          child: const Text('上一步'),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: TextButton(
                          onPressed: () async {
                            Navigator.of(sheetCtx).maybePop();
                            await applyProfile();
                          },
                          child: const Text('稍后再说，先看校内通知'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// v2.0 全局 Spotlight 万能搜索面板（同时搜课程、24 栋教学楼、71 校站通知、213 办事窗口与导师主页）。
Future<void> showSpotlightSearchSheet(
  BuildContext context, {
  required ValueChanged<int> onOpenTab,
}) async {
  final store = AppStore.instance;
  final dir = await HitContactsService.loadDirectory();
  if (!context.mounted) return;
  final ctrl = TextEditingController();
  var query = '';
  var results = <SpotlightItem>[];

  void runSearch(String raw, StateSetter setState) {
    query = raw;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      results = [];
    } else {
      final contactHits = HitContactsService.search(dir, trimmed, category: 'all');
      results = CampusLinkEngine.spotlightSearch(
        query: trimmed,
        timetable: store.activeTimetable,
        notices: store.marketItems,
        contactHits: contactHits,
      );
    }
    setState(() {});
  }

  await showSheet<void>(
    context: context,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final cs = sheetCtx.colorScheme;
        final bottomPad = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 10, 18, 22 + bottomPad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: HitTextField(
                        controller: ctrl,
                        hintText: '搜课程 / 教学楼 / 校内通知 / 办事窗口 / 导师姓名…',
                        onChanged: (v) => runSearch(v, setSheetState),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => Navigator.of(sheetCtx).maybePop(),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (query.trim().isEmpty) ...[
                  Text('大家常搜', style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _kSpotlightTags.map((tag) {
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ctrl.text = tag;
                          runSearch(tag, setSheetState);
                        },
                        child: HitTag(label: tag, color: hitPrimaryText(sheetCtx)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '一次同时搜索课表、24 栋教学楼导航、71 校站官方通知、213 个办事窗口与导师论文画像。',
                    style: AppTextStyle.caption2.of(sheetCtx).copyWith(color: cs.onSurfaceVariant, height: 1.45),
                  ),
                ] else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = results[idx];
                        final tint = item.kind == 'building'
                            ? hitGreen
                            : (item.kind == 'notice' ? hitAmber : hitPrimaryText(sheetCtx));
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(sheetCtx).maybePop();
                            if (item.kind == 'course' && item.courseRef != null) {
                              showCourseDetail(context, item.courseRef!, viewingWeek: 1);
                            } else if (item.kind == 'building' && item.buildingRef != null) {
                              HitCampusMap.openNavigation(item.buildingRef!, item.buildingRef!.name);
                            } else if (item.kind == 'notice' && item.noticeRef != null) {
                              final u = item.noticeRef!.sourceUrl;
                              if (u.startsWith('http://') || u.startsWith('https://')) {
                                openInAppBrowser(context, item.noticeRef!.title, u);
                              } else {
                                onOpenTab(2);
                              }
                            } else if (item.kind == 'contact') {
                              pushHitPage<void>(context, CampusContactsPage(initialQuery: item.actionPayload));
                            } else if (item.kind == 'people') {
                              pushHitPage<void>(context, PeopleSearchPage(initialQuery: item.actionPayload));
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                HitTag(label: item.badge, color: tint),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.footnote
                                            .of(sheetCtx, emphasized: true)
                                            .copyWith(color: cs.onSurface),
                                      ),
                                      if (item.subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyle.caption2
                                              .of(sheetCtx)
                                              .copyWith(color: cs.onSurfaceVariant),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Text(
                                  '›',
                                  style: AppTextStyle.subheadline.of(sheetCtx).copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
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
    ),
  );
  disposeControllersAfterSheet([ctrl]);
}

/// v2.0 哈工大本部一二校区/科学园校车实时倒计时 + 空教室快捷查询面板。
Future<void> showShuttleAndRoomsSheet(BuildContext context) async {
  final now = DateTime.now();
  var forceWeekend = now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;

  await showSheet<void>(
    context: context,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final cs = sheetCtx.colorScheme;
        final statuses = CampusLinkEngine.computeShuttleStatuses(forceWeekend: forceWeekend);
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '校车倒计时与空教室',
                            style: AppTextStyle.title3.of(sheetCtx, emphasized: true).copyWith(color: cs.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '一二校区通勤参考时刻与本部常用自习教学楼',
                            style: AppTextStyle.caption1.of(sheetCtx).copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => forceWeekend = false);
                        },
                        child: Container(
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: !forceWeekend ? hitPrimaryFill(sheetCtx) : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '工作日时刻',
                            style: AppTextStyle.caption1.of(sheetCtx, emphasized: !forceWeekend).copyWith(
                                  color: !forceWeekend ? const Color(0xFFFFFFFF) : cs.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => forceWeekend = true);
                        },
                        child: Container(
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: forceWeekend ? hitPrimaryFill(sheetCtx) : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '双休日时刻',
                            style: AppTextStyle.caption1.of(sheetCtx, emphasized: forceWeekend).copyWith(
                                  color: forceWeekend ? const Color(0xFFFFFFFF) : cs.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ...statuses.map((st) {
                        final soon = st.minutesUntil >= 0 && st.minutesUntil <= 20;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        st.route.name,
                                        style: AppTextStyle.footnote
                                            .of(sheetCtx, emphasized: true)
                                            .copyWith(color: cs.onSurface),
                                      ),
                                    ),
                                    HitTag(
                                      label: st.statusText,
                                      color: soon ? hitGreen : hitPrimaryText(sheetCtx),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${st.route.fromStop} → ${st.route.toStop}',
                                  style: AppTextStyle.caption2.of(sheetCtx).copyWith(color: cs.onSurfaceVariant),
                                ),
                                if (st.upcomingTimes.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: st.upcomingTimes.map((t) {
                                      return HitTag(label: t, color: hitPrimaryText(sheetCtx));
                                    }).toList(),
                                  ),
                                ],
                                const SizedBox(height: 5),
                                Text(
                                  st.route.note,
                                  style: AppTextStyle.caption2.of(sheetCtx).copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '本部场地课表与自习楼宇',
                                        style: AppTextStyle.footnote
                                            .of(sheetCtx, emphasized: true)
                                            .copyWith(color: cs.onSurface),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '直查实时空闲教室，或一键步行导航',
                                        style: AppTextStyle.caption2.of(sheetCtx).copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.of(sheetCtx).maybePop();
                                    openInAppBrowser(
                                      context,
                                      '本部场地课表（空教室）',
                                      GradEasUrls.gcourseClassroomPage,
                                    );
                                  },
                                  child: const Text('查空教室'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _kStudyBuildings.map((name) {
                                return GestureDetector(
                                  onTap: () {
                                    final b = HitCampusMap.matchBuilding(name);
                                    if (b != null) {
                                      HapticFeedback.selectionClick();
                                      Navigator.of(sheetCtx).maybePop();
                                      HitCampusMap.openNavigation(b, b.name);
                                    }
                                  },
                                  child: HitTag(label: '📍 $name', color: hitPrimaryText(sheetCtx)),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
