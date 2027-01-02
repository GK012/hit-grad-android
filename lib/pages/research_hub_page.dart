import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/calendar_service.dart';
import '../services/campus_link_engine.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/hit_segmented_control.dart';
import 'web_browser_page.dart';

class ResearchHubPage extends StatefulWidget {
  const ResearchHubPage({super.key, this.initialTab = 0});

  /// 0=培养轴, 1=报告, 2=成果DDL, 3=实践报销
  final int initialTab;

  @override
  State<ResearchHubPage> createState() => _ResearchHubPageState();
}

class _ResearchHubPageState extends State<ResearchHubPage> {
  late int _tab = widget.initialTab.clamp(0, 3);
  bool _editingTalkTarget = false;
  final _talkTargetCtrl = TextEditingController();

  @override
  void dispose() {
    _talkTargetCtrl.dispose();
    super.dispose();
  }

  void _openContextAddSheet() {
    HapticFeedback.selectionClick();
    switch (_tab) {
      case 0:
        _showAddMilestoneSheet();
        break;
      case 1:
        _showAddTalkSheet();
        break;
      case 2:
        _showAddOutputSheet();
        break;
      case 3:
        _showAddPracticeSheet();
        break;
    }
  }

  Future<void> _confirmSwitchTemplate(String trackId) async {
    final opt = ResearchHubHelper.trackOption(trackId);
    final ok = await showHitConfirm(
      context,
      title: '切换为「${opt.label}」培养模板',
      message: '将重置当前培养时间轴为「${opt.label}」官方参考节点（已记录的学术报告、成果 DDL、实践日志与报销备忘均完整保留）。',
      confirmText: '确认切换',
    );
    if (!ok || !mounted) return;
    final store = AppStore.instance;
    final hub = store.researchHub;
    hub.initializedTrack = opt.id;
    hub.milestones = ResearchHubHelper.defaultMilestonesForTrack(opt.id);
    await store.saveResearchHub(hub);
    final nextProfile = store.profile.copyWith(track: opt.id, talkTarget: opt.talkTarget);
    await store.saveProfile(nextProfile);
    if (mounted) showHitToast(context, '已切换为「${opt.label}」培养模板', level: BannerLevel.success);
  }

  Future<void> _cycleMilestoneStatus(CultivationMilestone ms) async {
    HapticFeedback.selectionClick();
    ms.status = ResearchHubHelper.nextMilestoneStatus(ms.status);
    await AppStore.instance.saveResearchHub(AppStore.instance.researchHub);
  }

  Future<void> _showMilestoneDetailSheet(CultivationMilestone ms) async {
    final dateCtrl = TextEditingController(text: ms.targetDateYmd);
    final noteCtrl = TextEditingController(text: ms.note);

    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final cs = ctx.colorScheme;
          return SafeArea(
            top: false,
            bottom: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.86),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
                children: [
                  const HitSheetGrabber(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ms.title,
                              style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              children: [
                                if (ms.stage.isNotEmpty) HitTag(label: ms.stage, color: hitPrimaryText(ctx)),
                                HitTag(
                                  label: ms.status == 'done'
                                      ? '已完成'
                                      : (ms.status == 'doing' ? '推进中' : '待开始'),
                                  color: ms.status == 'done'
                                      ? hitGreen
                                      : (ms.status == 'doing' ? hitAmber : cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).maybePop(),
                        icon: const GlyphIcon(AppGlyphs.close, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('目标截止日期（YYYY-MM-DD）',
                      style: AppTextStyle.caption1.of(ctx).copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: HitTextField(controller: dateCtrl, hintText: '如 2027-06-15')),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => setModal(() => dateCtrl.text = ResearchHubHelper.offsetYmd(30)),
                        child: const Text('+30天'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('节点说明与备忘',
                      style: AppTextStyle.caption1.of(ctx).copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  HitTextField(controller: noteCtrl, hintText: '记录要求、材料清单或专家意见', maxLines: 3),

                  if (ms.templateUrl.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    HitCard(
                      padding: const EdgeInsets.all(12),
                      radius: 14,
                      onPressed: () {
                        Navigator.of(ctx).maybePop();
                        openInAppBrowser(context, ms.templateLabel.isNotEmpty ? ms.templateLabel : '论文模板', ms.templateUrl);
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '参考模板：${ms.templateLabel.isNotEmpty ? ms.templateLabel : ms.templateUrl}',
                              style: AppTextStyle.footnote.of(ctx, emphasized: true).copyWith(color: hitPrimaryText(ctx)),
                            ),
                          ),
                          GlyphIcon(AppGlyphs.chevronForward, size: 15, color: hitPrimaryText(ctx)),
                        ],
                      ),
                    ),
                  ],

                  if (ms.linkedNoticeUrl.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    HitCard(
                      padding: const EdgeInsets.all(12),
                      radius: 14,
                      onPressed: () {
                        Navigator.of(ctx).maybePop();
                        openInAppBrowser(context, ms.title, ms.linkedNoticeUrl);
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '查看关联的校内官方通知原文',
                              style: AppTextStyle.footnote.of(ctx, emphasized: true).copyWith(color: hitPrimaryText(ctx)),
                            ),
                          ),
                          GlyphIcon(AppGlyphs.chevronForward, size: 15, color: hitPrimaryText(ctx)),
                        ],
                      ),
                    ),
                  ],

                  if (ms.checklist.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      '哈工大专属自检清单（${ms.checklist.where((c) => c.done).length}/${ms.checklist.length}）',
                      style: AppTextStyle.footnote.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: 8),
                    HitCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      radius: 16,
                      child: Column(
                        children: [
                          for (var i = 0; i < ms.checklist.length; i++) ...[
                            PressSurface(
                              fill: const Color(0x00000000),
                              shape: AppShape.all(12),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              onPressed: () async {
                                HapticFeedback.selectionClick();
                                ms.checklist[i].done = !ms.checklist[i].done;
                                setModal(() {});
                                await AppStore.instance.saveResearchHub(AppStore.instance.researchHub);
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ms.checklist[i].done ? hitGreen : const Color(0x00000000),
                                      border: Border.all(
                                        color: ms.checklist[i].done ? hitGreen : cs.onSurfaceVariant,
                                        width: 1.6,
                                      ),
                                    ),
                                    child: ms.checklist[i].done
                                        ? const GlyphIcon(AppGlyphs.check, size: 13, color: Color(0xFFFFFFFF))
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      ms.checklist[i].text,
                                      style: AppTextStyle.caption1.of(ctx).copyWith(
                                            color: ms.checklist[i].done ? cs.onSurfaceVariant : cs.onSurface,
                                            decoration: ms.checklist[i].done ? TextDecoration.lineThrough : null,
                                            height: 1.45,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < ms.checklist.length - 1) const HitDivider(indent: 12),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () async {
                          final d = dateCtrl.text.trim();
                          if (ResearchHubHelper.parseYmdMs(d) <= 0) {
                            showHitToast(context, '请先填写有效日期（YYYY-MM-DD）再写入日历', level: BannerLevel.warning);
                            return;
                          }
                          final res = await GradCalendarService.addSingleDeadlineEvent(
                            title: ms.title,
                            dateYmd: d,
                            description: noteCtrl.text.trim(),
                          );
                          if (mounted) {
                            showHitToast(context, res.message,
                                level: res.success ? BannerLevel.success : BannerLevel.warning);
                          }
                        },
                        child: const Text('写日历'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          final hub = AppStore.instance.researchHub;
                          hub.milestones.removeWhere((x) => x.id == ms.id);
                          await AppStore.instance.saveResearchHub(hub);
                          if (ctx.mounted) Navigator.of(ctx).maybePop();
                          if (mounted) showHitToast(context, '已删除该培养节点');
                        },
                        child: Text('删除', style: TextStyle(color: cs.error)),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () async {
                          final d = dateCtrl.text.trim();
                          if (d.isNotEmpty && ResearchHubHelper.parseYmdMs(d) <= 0) {
                            showHitToast(context, '日期格式应为 YYYY-MM-DD', level: BannerLevel.warning);
                            return;
                          }
                          ms.targetDateYmd = d;
                          ms.note = noteCtrl.text.trim();
                          await AppStore.instance.saveResearchHub(AppStore.instance.researchHub);
                          if (ctx.mounted) Navigator.of(ctx).maybePop();
                          if (mounted) showHitToast(context, '已保存节点修改', level: BannerLevel.success);
                        },
                        child: const Text('保存修改'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    disposeControllersAfterSheet([dateCtrl, noteCtrl]);
  }

  Future<void> _showAddMilestoneSheet() async {
    final titleCtrl = TextEditingController();
    final stageCtrl = TextEditingController(text: '自定义节点');
    final dateCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Text('新增培养节点',
                    style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                const SizedBox(height: 10),
                HitTextField(controller: titleCtrl, hintText: '节点标题（如：学院中期答辩 / 学位论文送审）'),
                const SizedBox(height: 8),
                HitTextField(controller: stageCtrl, hintText: '阶段标签（如：研二上 / 第3学年）'),
                const SizedBox(height: 8),
                HitTextField(controller: dateCtrl, hintText: '目标日期 YYYY-MM-DD（选填）'),
                const SizedBox(height: 8),
                HitTextField(controller: noteCtrl, hintText: '说明与材料要求（选填）', maxLines: 2),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final t = titleCtrl.text.trim();
                      if (t.isEmpty) return;
                      final hub = AppStore.instance.researchHub;
                      hub.milestones.add(CultivationMilestone(
                        title: t,
                        stage: stageCtrl.text.trim().isNotEmpty ? stageCtrl.text.trim() : '自定义节点',
                        status: 'doing',
                        targetDateYmd: ResearchHubHelper.parseYmdMs(dateCtrl.text.trim()) > 0
                            ? dateCtrl.text.trim()
                            : '',
                        note: noteCtrl.text.trim(),
                      ));
                      await AppStore.instance.saveResearchHub(hub);
                      if (ctx.mounted) Navigator.of(ctx).maybePop();
                      if (mounted) showHitToast(context, '已添加到培养时间轴', level: BannerLevel.success);
                    },
                    child: const Text('添加到培养时间轴'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([titleCtrl, stageCtrl, dateCtrl, noteCtrl]);
  }

  Future<void> _showAddTalkSheet() async {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: ResearchHubHelper.todayYmd());
    final speakerCtrl = TextEditingController();
    final locCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Text('学术报告听讲打卡',
                    style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                const SizedBox(height: 10),
                HitTextField(controller: titleCtrl, hintText: '报告主题（必填）'),
                const SizedBox(height: 8),
                HitTextField(controller: dateCtrl, hintText: '日期 YYYY-MM-DD'),
                const SizedBox(height: 8),
                HitTextField(controller: speakerCtrl, hintText: '主讲人 / 学院（选填）'),
                const SizedBox(height: 8),
                HitTextField(controller: locCtrl, hintText: '地点 / 线上会议号（选填）'),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final t = titleCtrl.text.trim();
                      if (t.isEmpty) return;
                      final hub = AppStore.instance.researchHub;
                      hub.talks.insert(
                        0,
                        AcademicTalkItem(
                          title: t,
                          dateYmd: dateCtrl.text.trim().isNotEmpty
                              ? dateCtrl.text.trim()
                              : ResearchHubHelper.todayYmd(),
                          speaker: speakerCtrl.text.trim(),
                          location: locCtrl.text.trim(),
                        ),
                      );
                      await AppStore.instance.saveResearchHub(hub);
                      if (ctx.mounted) Navigator.of(ctx).maybePop();
                      if (mounted) showHitToast(context, '学术报告 +1 打卡成功', level: BannerLevel.success);
                    },
                    child: const Text('确认打卡 (+1)'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([titleCtrl, dateCtrl, speakerCtrl, locCtrl]);
  }

  Future<void> _showAddOutputSheet() async {
    var kind = 'paper';
    final titleCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final rankCtrl = TextEditingController();
    final absCtrl = TextEditingController();
    final fullCtrl = TextEditingController();
    final rebCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final cs = ctx.colorScheme;
          return SafeArea(
            top: false,
            bottom: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.86),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
                children: [
                  const HitSheetGrabber(),
                  const SizedBox(height: 14),
                  Text('新增成果与三段式截稿 DDL',
                      style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in const [
                        ('paper', '学术论文'),
                        ('patent', '发明专利'),
                        ('report', '工程报告/标准'),
                        ('prototype', '系统/样机'),
                      ])
                        GestureDetector(
                          onTap: () => setModal(() => kind = k.$1),
                          child: HitTag(
                            label: k.$2,
                            color: kind == k.$1 ? hitPrimaryText(ctx) : cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  HitTextField(controller: titleCtrl, hintText: '成果标题（必填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: venueCtrl, hintText: '目标期刊 / 会议 / 专利局 / 认定机构'),
                  const SizedBox(height: 8),
                  HitTextField(controller: rankCtrl, hintText: '级别标签（如 SCI 一区 / CCF-A / 发明专利）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: absCtrl, hintText: '摘要截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: fullCtrl, hintText: '正文截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: rebCtrl, hintText: 'Rebuttal / 返修截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: noteCtrl, hintText: '备注与修改要点（选填）', maxLines: 2),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final t = titleCtrl.text.trim();
                        if (t.isEmpty) return;
                        final hub = AppStore.instance.researchHub;
                        hub.outputs.insert(
                          0,
                          ResearchOutputItem(
                            kind: kind,
                            title: t,
                            venue: venueCtrl.text.trim(),
                            rankTag: rankCtrl.text.trim(),
                            status: rebCtrl.text.trim().isNotEmpty ? 'rebuttal' : 'writing',
                            abstractDdlYmd: absCtrl.text.trim(),
                            fullDdlYmd: fullCtrl.text.trim(),
                            rebuttalDdlYmd: rebCtrl.text.trim(),
                            note: noteCtrl.text.trim(),
                          ),
                        );
                        await AppStore.instance.saveResearchHub(hub);
                        if (ctx.mounted) Navigator.of(ctx).maybePop();
                        if (mounted) showHitToast(context, '已加入成果与截稿看板', level: BannerLevel.success);
                      },
                      child: const Text('加入成果与截稿看板'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    disposeControllersAfterSheet([
      titleCtrl,
      venueCtrl,
      rankCtrl,
      absCtrl,
      fullCtrl,
      rebCtrl,
      noteCtrl,
    ]);
  }

  Future<void> _showEditOutputSheet(ResearchOutputItem target) async {
    var kind = target.kind;
    final titleCtrl = TextEditingController(text: target.title);
    final venueCtrl = TextEditingController(text: target.venue);
    final rankCtrl = TextEditingController(text: target.rankTag);
    final absCtrl = TextEditingController(text: target.abstractDdlYmd);
    final fullCtrl = TextEditingController(text: target.fullDdlYmd);
    final rebCtrl = TextEditingController(text: target.rebuttalDdlYmd);
    final noteCtrl = TextEditingController(text: target.note);
    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final cs = ctx.colorScheme;
          return SafeArea(
            top: false,
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HitSheetGrabber(),
                  const SizedBox(height: 12),
                  Text('编辑成果与截稿节点', style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final k in const [('paper', '论文'), ('patent', '专利'), ('report', '工程报告'), ('prototype', '样机')])
                        GestureDetector(
                          onTap: () => setModal(() => kind = k.$1),
                          child: HitTag(label: k.$2, color: kind == k.$1 ? hitPrimaryText(ctx) : cs.onSurfaceVariant),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  HitTextField(controller: titleCtrl, hintText: '成果标题（必填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: venueCtrl, hintText: '目标期刊 / 会议 / 专利局'),
                  const SizedBox(height: 8),
                  HitTextField(controller: rankCtrl, hintText: '级别标签（如 SCI 一区 / CCF-A）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: absCtrl, hintText: '摘要截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: fullCtrl, hintText: '正文截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: rebCtrl, hintText: 'Rebuttal / 返修截稿 YYYY-MM-DD（选填）'),
                  const SizedBox(height: 8),
                  HitTextField(controller: noteCtrl, hintText: '备注与修改要点', maxLines: 2),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final t = titleCtrl.text.trim();
                        if (t.isEmpty) return;
                        target.kind = kind;
                        target.title = t;
                        target.venue = venueCtrl.text.trim();
                        target.rankTag = rankCtrl.text.trim();
                        target.abstractDdlYmd = absCtrl.text.trim();
                        target.fullDdlYmd = fullCtrl.text.trim();
                        target.rebuttalDdlYmd = rebCtrl.text.trim();
                        target.note = noteCtrl.text.trim();
                        await AppStore.instance.saveResearchHub(AppStore.instance.researchHub);
                        if (ctx.mounted) Navigator.of(ctx).maybePop();
                        if (mounted) showHitToast(context, '已保存成果修改', level: BannerLevel.success);
                      },
                      child: const Text('保存修改'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    disposeControllersAfterSheet([titleCtrl, venueCtrl, rankCtrl, absCtrl, fullCtrl, rebCtrl, noteCtrl]);
  }

  Future<void> _showPresetPickerSheet() async {
    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.84),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '工科 / CCF 顶会与基金截稿参考库',
                        style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final p in curatedDeadlinePresets) ...[
                  HitCard(
                    padding: const EdgeInsets.all(14),
                    radius: 16,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    p.title,
                                    style: AppTextStyle.subheadline.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                                  ),
                                  HitTag(label: p.rankTag, color: hitPrimaryText(ctx)),
                                  HitTag(label: p.domain, color: cs.onSurfaceVariant),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p.fullName,
                                style: AppTextStyle.caption2.of(ctx).copyWith(color: cs.onSurfaceVariant),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.typicalCycle,
                                style: AppTextStyle.caption1.of(ctx).copyWith(color: cs.onSurface),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            final hub = AppStore.instance.researchHub;
                            hub.outputs.insert(
                              0,
                              ResearchOutputItem(
                                kind: 'paper',
                                title: '${p.title} 投稿计划（点击可改题）',
                                venue: p.fullName,
                                rankTag: p.rankTag,
                                status: 'writing',
                                abstractDdlYmd: p.defaultAbstractYmd,
                                fullDdlYmd: p.defaultFullYmd,
                                rebuttalDdlYmd: p.defaultRebuttalYmd,
                                note: '${p.typicalCycle} · 官网：${p.url}',
                              ),
                            );
                            await AppStore.instance.saveResearchHub(hub);
                            if (ctx.mounted) Navigator.of(ctx).maybePop();
                            if (mounted) showHitToast(context, '已将 ${p.title} 加入截稿看板', level: BannerLevel.success);
                          },
                          child: const Text('关注'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddPracticeSheet() async {
    final periodCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: ResearchHubHelper.todayYmd());
    final workCtrl = TextEditingController();
    final issueCtrl = TextEditingController();
    final feedbackCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (ctx) {
        final cs = ctx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Text('新增入企 / 基地实践记录',
                    style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                const SizedBox(height: 10),
                HitTextField(controller: periodCtrl, hintText: '周期（如：12月第4周）'),
                const SizedBox(height: 8),
                HitTextField(controller: dateCtrl, hintText: '日期 YYYY-MM-DD'),
                const SizedBox(height: 8),
                HitTextField(controller: workCtrl, hintText: '核心工程进展（必填）', maxLines: 3),
                const SizedBox(height: 8),
                HitTextField(controller: issueCtrl, hintText: '存在问题与攻关点（选填）', maxLines: 2),
                const SizedBox(height: 8),
                HitTextField(controller: feedbackCtrl, hintText: '校内/企业导师指导意见（选填）', maxLines: 2),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final w = workCtrl.text.trim();
                      if (w.isEmpty) return;
                      final hub = AppStore.instance.researchHub;
                      hub.practiceLogs.insert(
                        0,
                        PracticeLogEntry(
                          dateYmd: dateCtrl.text.trim().isNotEmpty
                              ? dateCtrl.text.trim()
                              : ResearchHubHelper.todayYmd(),
                          periodLabel: periodCtrl.text.trim(),
                          workDone: w,
                          issues: issueCtrl.text.trim(),
                          advisorFeedback: feedbackCtrl.text.trim(),
                        ),
                      );
                      await AppStore.instance.saveResearchHub(hub);
                      if (ctx.mounted) Navigator.of(ctx).maybePop();
                      if (mounted) showHitToast(context, '已保存实践记录', level: BannerLevel.success);
                    },
                    child: const Text('保存实践记录'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([periodCtrl, dateCtrl, workCtrl, issueCtrl, feedbackCtrl]);
  }

  Future<void> _showAddReimbSheet() async {
    var category = '差旅';
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: ResearchHubHelper.todayYmd());
    final voucherCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final cs = ctx.colorScheme;
          return SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HitSheetGrabber(),
                  const SizedBox(height: 14),
                  Text('记一笔补贴 / 科研报销',
                      style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in const ['补贴', '差旅', '测试费', '版面费', '耗材'])
                        GestureDetector(
                          onTap: () => setModal(() => category = c),
                          child: HitTag(
                            label: c,
                            color: category == c ? hitPrimaryText(ctx) : cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  HitTextField(controller: titleCtrl, hintText: '报销/补贴事由（必填）'),
                  const SizedBox(height: 8),
                  HitTextField(
                    controller: amtCtrl,
                    hintText: '金额（元，如 786.5）',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 8),
                  HitTextField(controller: dateCtrl, hintText: '日期 YYYY-MM-DD'),
                  const SizedBox(height: 8),
                  HitTextField(controller: voucherCtrl, hintText: '财务预约单号 / 发票备注（选填）'),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final t = titleCtrl.text.trim();
                        final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                        if (t.isEmpty || amt <= 0) {
                          showHitToast(context, '请填写事由与大于 0 的金额', level: BannerLevel.warning);
                          return;
                        }
                        final hub = AppStore.instance.researchHub;
                        hub.reimbursements.insert(
                          0,
                          ReimbursementItem(
                            title: t,
                            category: category,
                            amountYuan: amt,
                            status: 'pending',
                            dateYmd: dateCtrl.text.trim(),
                            voucherNo: voucherCtrl.text.trim(),
                          ),
                        );
                        await AppStore.instance.saveResearchHub(hub);
                        if (ctx.mounted) Navigator.of(ctx).maybePop();
                        if (mounted) showHitToast(context, '已保存到经费备忘', level: BannerLevel.success);
                      },
                      child: const Text('保存到经费备忘'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    disposeControllersAfterSheet([titleCtrl, amtCtrl, dateCtrl, voucherCtrl]);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final hub = store.researchHub;
        final profile = store.profile;
        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '硕博培养与科研台账',
            leading: hitBackButton(context),
            actions: [
              IconButton.filled(
                tooltip: '新增条目',
                onPressed: _openContextAddSheet,
                icon: const GlyphIcon(AppGlyphs.add, size: 18),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  ResearchHubHelper.profileBadgeText(profile),
                  style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                ),
              ),
              // 4-Segment Liquid Glass Control: 0=培养轴, 1=报告, 2=成果DDL, 3=实践报销
              HitSegmentedControl<int>(
                value: _tab,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setState(() => _tab = v);
                },
                segments: const [
                  HitSegment(value: 0, label: '培养轴'),
                  HitSegment(value: 1, label: '报告'),
                  HitSegment(value: 2, label: '成果DDL'),
                  HitSegment(value: 3, label: '实践报销'),
                ],
              ),
              const SizedBox(height: 12),
              if (_tab == 0)
                ..._buildTimelineTab(context, hub, profile)
              else if (_tab == 1)
                ..._buildTalksTab(context, hub, profile)
              else if (_tab == 2)
                ..._buildOutputsTab(context, hub)
              else
                ..._buildPracticeReimbTab(context, hub, profile),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildTimelineTab(BuildContext context, ResearchHubState hub, GradProfileConfig profile) {
    final cs = context.colorScheme;
    final doneCount = hub.milestones.where((m) => m.status == 'done').length;
    final total = hub.milestones.length;
    final ratio = total > 0 ? (doneCount / total).clamp(0.0, 1.0) : 0.0;

    return [
      HitCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _HubRing(
                  value: ratio,
                  label: '$doneCount/$total',
                  color: doneCount == total && total > 0 ? hitGreen : hitPrimaryText(context),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '培养全周期进度',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '轻点左侧圆标快速打卡，点卡片查看盲审自检清单与设 DDL',
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in const [
                  ('phd_academic', '学博模板'),
                  ('phd_nsee', '卓工专项模板'),
                  ('master_academic', '硕士模板'),
                ])
                  GestureDetector(
                    onTap: () => _confirmSwitchTemplate(t.$1),
                    child: HitTag(
                      label: t.$2,
                      color: hub.track == t.$1 ? hitPrimaryText(context) : cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => openInAppBrowser(context, 'hithesis 哈工大 LaTeX 模板', hitThesisLatexUrl),
              child: const Text('hithesis LaTeX 模板'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () => openInAppBrowser(context, 'HIT-Thesis Typst 模板', hitThesisTypstUrl),
              child: const Text('HIT-Thesis Typst'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < hub.milestones.length; i++) ...[
        Builder(builder: (context) {
          final ms = hub.milestones[i];
          final days = ResearchHubHelper.daysUntilYmd(ms.targetDateYmd);
          final chkDone = ms.checklist.where((c) => c.done).length;
          return HitCard(
            onPressed: () => _showMilestoneDetailSheet(ms),
            padding: const EdgeInsets.all(14),
            radius: 18,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _cycleMilestoneStatus(ms),
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ms.status == 'done'
                          ? hitGreen
                          : (ms.status == 'doing' ? hitPrimaryFill(context) : SurfaceLevel.block.colorOf(cs)),
                    ),
                    child: ms.status == 'done'
                        ? const GlyphIcon(AppGlyphs.check, size: 15, color: Color(0xFFFFFFFF))
                        : Text(
                            '${i + 1}',
                            style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(
                                  color: ms.status == 'doing' ? const Color(0xFFFFFFFF) : cs.onSurfaceVariant,
                                ),
                          ),
                  ),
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
                              ms.title,
                              style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(
                                    color: ms.status == 'done' ? cs.onSurfaceVariant : cs.onSurface,
                                    decoration: ms.status == 'done' ? TextDecoration.lineThrough : null,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (days != null && ms.status != 'done')
                            HitTag(
                              label: ResearchHubHelper.formatDaysLeft(days),
                              color: days <= 14 ? cs.error : hitAmber,
                            )
                          else
                            HitTag(
                              label: ms.status == 'done'
                                  ? '已完成'
                                  : (ms.status == 'doing' ? '推进中' : ms.stage),
                              color: ms.status == 'done'
                                  ? hitGreen
                                  : (ms.status == 'doing' ? hitPrimaryText(context) : cs.onSurfaceVariant),
                            ),
                        ],
                      ),
                      if (ms.note.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ms.note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                        ),
                      ],
                      if (ms.targetDateYmd.isNotEmpty || ms.checklist.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          children: [
                            if (ms.targetDateYmd.isNotEmpty)
                              Text(
                                '目标：${ms.targetDateYmd}',
                                style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                              ),
                            if (ms.checklist.isNotEmpty)
                              Text(
                                '自检清单 $chkDone/${ms.checklist.length}',
                                style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(
                                      color: chkDone == ms.checklist.length ? hitGreen : hitPrimaryText(context),
                                    ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _buildTalksTab(BuildContext context, ResearchHubState hub, GradProfileConfig profile) {
    final cs = context.colorScheme;
    final target = profile.talkTarget.clamp(1, 100);
    final met = hub.talks.length >= target;

    return [
      HitCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _HubRing(
                  value: (hub.talks.length / target).clamp(0.0, 1.0),
                  label: '${hub.talks.length}/$target',
                  color: met ? hitGreen : hitPrimaryText(context),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        met ? '学术活动次数已达标' : '学术报告听讲进度',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '在「校内」查看讲座通知时可一键记入本台账，毕业前一键导出提交学院考核。',
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _showAddTalkSheet,
                    child: const Text('+1 记一次报告'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: ResearchHubHelper.exportTalksSummaryText(hub.talks, target)),
                    );
                    showHitToast(context, '已复制学术报告听讲清单到剪贴板', level: BannerLevel.success);
                  },
                  child: const Text('导出清单'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    _talkTargetCtrl.text = '$target';
                    setState(() => _editingTalkTarget = !_editingTalkTarget);
                  },
                  child: const Text('设目标'),
                ),
              ],
            ),
            if (_editingTalkTarget) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: HitTextField(
                      controller: _talkTargetCtrl,
                      hintText: '目标次数（1–100）',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final v = int.tryParse(_talkTargetCtrl.text.trim());
                      if (v == null || v < 1 || v > 100) {
                        showHitToast(context, '请输入 1–100 之间的整数', level: BannerLevel.warning);
                        return;
                      }
                      await AppStore.instance.saveProfile(profile.copyWith(talkTarget: v));
                      setState(() => _editingTalkTarget = false);
                      if (mounted) showHitToast(context, '已更新学术报告目标为 $v 次', level: BannerLevel.success);
                    },
                    child: const Text('保存'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (hub.talks.isEmpty)
        HitCard(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              '尚未记录学术报告听讲，点击「+1 记一次报告」或从校内通知一键记入。',
              style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        )
      else
        for (var i = 0; i < hub.talks.length; i++) ...[
          HitCard(
            padding: const EdgeInsets.all(14),
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HitTag(label: '#${hub.talks.length - i}', color: hitPrimaryText(context)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hub.talks[i].dateYmd,
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        hub.talks.removeAt(i);
                        await AppStore.instance.saveResearchHub(hub);
                      },
                      child: Text('删除', style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  hub.talks[i].title,
                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                ),
                if (hub.talks[i].speaker.isNotEmpty || hub.talks[i].location.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    [hub.talks[i].speaker, hub.talks[i].location].where((e) => e.isNotEmpty).join(' · '),
                    style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
                if (hub.talks[i].sourceUrl.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => openInAppBrowser(context, hub.talks[i].title, hub.talks[i].sourceUrl),
                    child: Text(
                      '查看原讲座通知 ›',
                      style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
    ];
  }

  List<Widget> _buildOutputsTab(BuildContext context, ResearchHubState hub) {
    final cs = context.colorScheme;
    return [
      HitCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '多元成果与三段式截稿看板',
              style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              '兼容论文 / 发明专利 / 工程报告 / 样机，支持摘要·正文·Rebuttal 倒计时',
              style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(onPressed: _showAddOutputSheet, child: const Text('+ 新增成果')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(onPressed: _showPresetPickerSheet, child: const Text('工科/CCF 截稿库')),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (hub.outputs.isEmpty)
        HitCard(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              '暂无在研论文或专利条目，点击上方按钮添加或从截稿参考库一键关注。',
              style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        )
      else
        for (var i = 0; i < hub.outputs.length; i++) ...[
          Builder(builder: (context) {
            final out = hub.outputs[i];
            final activeDdl = ResearchHubHelper.activeOutputDeadline(out);
            final statusColor = out.status == 'accepted'
                ? hitGreen
                : (out.status == 'rebuttal' ? cs.error : hitAmber);
            final stageDdls = <(String, String)>[
              if (out.abstractDdlYmd.isNotEmpty) ('摘要', out.abstractDdlYmd),
              if (out.fullDdlYmd.isNotEmpty) ('正文', out.fullDdlYmd),
              if (out.rebuttalDdlYmd.isNotEmpty) ('Rebuttal', out.rebuttalDdlYmd),
            ];
            return HitCard(
              padding: const EdgeInsets.all(14),
              radius: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      HitTag(label: ResearchHubHelper.outputKindLabel(out.kind), color: hitPrimaryText(context)),
                      if (out.rankTag.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        HitTag(label: out.rankTag, color: cs.onSurfaceVariant),
                      ],
                      const Spacer(),
                      GestureDetector(
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          out.status = ResearchHubHelper.nextOutputStatus(out.status);
                          await AppStore.instance.saveResearchHub(hub);
                        },
                        child: HitTag(
                          label: '${ResearchHubHelper.outputStatusLabel(out.status)} ↻',
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _showEditOutputSheet(out),
                    child: Text(
                      out.title,
                      style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                    ),
                  ),
                  if (out.venue.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      '投向 / 认定机构：${out.venue}',
                      style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                  if (stageDdls.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in stageDdls)
                          Builder(builder: (context) {
                            final left = ResearchHubHelper.daysUntilYmd(d.$2);
                            final urgent = left != null && left <= 7;
                            return HitTag(
                              label: '${d.$1} ${d.$2} · ${ResearchHubHelper.formatDaysLeft(left)}',
                              color: urgent ? cs.error : hitAmber,
                            );
                          }),
                      ],
                    ),
                  ],
                  if (out.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      out.note,
                      style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (activeDdl != null)
                        GestureDetector(
                          onTap: () async {
                            final res = await GradCalendarService.addSingleDeadlineEvent(
                              title: '${out.title}（${activeDdl.label}）',
                              dateYmd: activeDdl.ymd,
                              description: '${out.venue} ${out.note}'.trim(),
                            );
                            if (mounted) {
                              showHitToast(context, res.message,
                                  level: res.success ? BannerLevel.success : BannerLevel.warning);
                            }
                          },
                          child: Text(
                            '写入日历提醒',
                            style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                          ),
                        ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => _showEditOutputSheet(out),
                        child: Text(
                          '编辑',
                          style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: () async {
                          final ok = await showHitConfirm(
                            context,
                            title: '删除该成果条目',
                            message: '确定要删除「${out.title}」吗？',
                            confirmText: '删除',
                            destructive: true,
                          );
                          if (!ok) return;
                          hub.outputs.removeAt(i);
                          await AppStore.instance.saveResearchHub(hub);
                        },
                        child: Text('删除', style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
    ];
  }

  List<Widget> _buildPracticeReimbTab(BuildContext context, ResearchHubState hub, GradProfileConfig profile) {
    final cs = context.colorScheme;
    final reimbSum = ResearchHubHelper.computeReimbursementSummary(hub.reimbursements);

    return [
      // Module A: Practice Logs
      HitCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '入企 / 基地专业实践速记',
              style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              '常驻：${ResearchHubHelper.baseLabel(profile)}'
              '${profile.enterpriseAdvisor.isNotEmpty ? ' · 企业导师：${profile.enterpriseAdvisor}' : ''}',
              style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(onPressed: _showAddPracticeSheet, child: const Text('+ 记实践进展')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      final md = ResearchHubHelper.exportPracticeReportMarkdown(hub.practiceLogs, profile);
                      Clipboard.setData(ClipboardData(text: md));
                      showHitToast(context, '已复制 Markdown 实践月报到剪贴板', level: BannerLevel.success);
                    },
                    child: const Text('导出 Markdown 月报'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final report = CampusLinkEngine.generateWeeklyMeetingReport(
                    profile: profile,
                    hub: hub,
                    tasks: AppStore.instance.tasks,
                  );
                  Clipboard.setData(ClipboardData(text: report));
                  showHitToast(context, '已一键生成本周组会周报并复制到剪贴板！', level: BannerLevel.success);
                },
                child: const Text('✨ 一键生成周五组会周报（实验 · 论文 · 计划）'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < hub.practiceLogs.length; i++) ...[
        HitCard(
          padding: const EdgeInsets.all(14),
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    hub.practiceLogs[i].periodLabel.isNotEmpty
                        ? hub.practiceLogs[i].periodLabel
                        : hub.practiceLogs[i].dateYmd,
                    style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hub.practiceLogs[i].dateYmd,
                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () async {
                      hub.practiceLogs.removeAt(i);
                      await AppStore.instance.saveResearchHub(hub);
                    },
                    child: Text('删除', style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '进展：${hub.practiceLogs[i].workDone}',
                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurface, height: 1.45),
              ),
              if (hub.practiceLogs[i].issues.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '问题：${hub.practiceLogs[i].issues}',
                  style: AppTextStyle.caption1.of(context).copyWith(color: hitAmber, height: 1.45),
                ),
              ],
              if (hub.practiceLogs[i].advisorFeedback.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '导师意见：${hub.practiceLogs[i].advisorFeedback}',
                  style: AppTextStyle.caption1.of(context).copyWith(color: hitPrimaryText(context), height: 1.45),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],

      const SizedBox(height: 6),
      // Module B: Reimbursements
      HitCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '补贴与科研报销备忘',
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                  ),
                ),
                GestureDetector(
                  onTap: () => openInAppBrowser(context, '哈工大财务处综合平台', hitCwcUrl),
                  child: Text(
                    '打开财务处 cwc ›',
                    style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitPrimaryText(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ReimbSummaryBox(
                    label: '待报销',
                    value: '¥${reimbSum.pendingTotal.toStringAsFixed(0)}',
                    color: hitAmber,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ReimbSummaryBox(
                    label: '审批中',
                    value: '¥${reimbSum.processingTotal.toStringAsFixed(0)}',
                    color: hitPrimaryText(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ReimbSummaryBox(
                    label: '已到账',
                    value: '¥${reimbSum.paidTotal.toStringAsFixed(0)}',
                    color: hitGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _showAddReimbSheet,
                child: const Text('+ 记一笔补贴 / 差旅 / 测试费'),
              ),
            ),
            if (hub.reimbursements.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (var i = 0; i < hub.reimbursements.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                HitTag(label: hub.reimbursements[i].category, color: cs.onSurfaceVariant),
                                Text(
                                  hub.reimbursements[i].title,
                                  style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                hub.reimbursements[i].dateYmd,
                                if (hub.reimbursements[i].voucherNo.isNotEmpty) '单号 ${hub.reimbursements[i].voucherNo}',
                                hub.reimbursements[i].note,
                              ].where((e) => e.isNotEmpty).join(' · '),
                              style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '¥${hub.reimbursements[i].amountYuan.toStringAsFixed(2)}',
                            style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  HapticFeedback.selectionClick();
                                  hub.reimbursements[i].status =
                                      ResearchHubHelper.nextReimbursementStatus(hub.reimbursements[i].status);
                                  await AppStore.instance.saveResearchHub(hub);
                                },
                                child: HitTag(
                                  label: '${ResearchHubHelper.reimbursementStatusLabel(hub.reimbursements[i].status)} ↻',
                                  color: hub.reimbursements[i].status == 'paid'
                                      ? hitGreen
                                      : (hub.reimbursements[i].status == 'processing'
                                          ? hitPrimaryText(context)
                                          : hitAmber),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () async {
                                  hub.reimbursements.removeAt(i);
                                  await AppStore.instance.saveResearchHub(hub);
                                },
                                child: Text('删', style: AppTextStyle.caption1.of(context).copyWith(color: cs.error)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (i < hub.reimbursements.length - 1) const HitDivider(),
              ],
            ],
          ],
        ),
      ),
    ];
  }
}

class _HubRing extends StatelessWidget {
  const _HubRing({required this.value, required this.label, required this.color});

  final double value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return SizedBox(
      width: 54,
      height: 54,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(54, 54),
            painter: _HubRingPainter(
              value: value,
              color: color,
              trackColor: cs.outlineVariant.withValues(alpha: 0.38),
            ),
          ),
          Text(
            label,
            style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(color: cs.onSurface),
          ),
        ],
      ),
    );
  }
}

class _HubRingPainter extends CustomPainter {
  const _HubRingPainter({required this.value, required this.color, required this.trackColor});

  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = (size.width - 6) / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..color = trackColor,
    );
    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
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
  bool shouldRepaint(_HubRingPainter old) => old.value != value || old.color != color;
}

class _ReimbSummaryBox extends StatelessWidget {
  const _ReimbSummaryBox({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.12),
        shape: AppShape.all(12),
      ),
      child: Column(
        children: [
          Text(value, style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: color)),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyle.caption2.of(context).copyWith(color: context.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
