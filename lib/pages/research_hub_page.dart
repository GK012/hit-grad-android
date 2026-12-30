import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/research_models.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class ResearchHubPage extends StatefulWidget {
  const ResearchHubPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<ResearchHubPage> createState() => _ResearchHubPageState();
}

class _ResearchHubPageState extends State<ResearchHubPage> {
  late int _tab = widget.initialTab;

  static const _blindReviewChecklist = [
    '隐去作者姓名、学号及联系方式',
    '隐去导师姓名与副导师/企业导师姓名',
    '隐去课题组名称与实验室具体门牌',
    '致谢页整页匿名或暂删',
    '发表成果列表中作者改为“本人”并隐去基金项目编号',
    '清理 PDF 文档属性（作者/标题/机构元数据）',
  ];

  Future<void> _switchTrack(String track) async {
    final store = AppStore.instance;
    final hub = store.researchHub;
    hub.track = track;
    hub.targetTalks = track == 'phd_academic' ? 10 : (track == 'phd_special' ? 8 : 6);
    hub.milestones = ResearchHubState.defaultMilestonesForTrack(track);
    await store.saveResearchHub(hub);
    if (mounted) showHitToast(context, '已切换培养方案并更新里程碑模板', level: BannerLevel.success);
  }

  Future<void> _addOutput() async {
    final titleCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final ddlCtrl = TextEditingController();
    final ok = await _showSimpleDialog(
      title: '新增论文 / 专利 / 返修 DDL',
      fields: [
        ('标题（如 IEEE/CCF 论文或发明专利）', titleCtrl),
        ('期刊 / 会议 / 专利类型', venueCtrl),
        ('截止日期（如 2027-03-15）', ddlCtrl),
      ],
    );
    if (!ok || titleCtrl.text.trim().isEmpty) return;
    final hub = AppStore.instance.researchHub;
    hub.outputs.insert(
      0,
      ResearchOutputItem()
        ..id = generateId('out')
        ..title = titleCtrl.text.trim()
        ..venue = venueCtrl.text.trim()
        ..deadline = ddlCtrl.text.trim()
        ..stage = 'drafting',
    );
    await AppStore.instance.saveResearchHub(hub);
  }

  Future<void> _addTalk() async {
    final titleCtrl = TextEditingController();
    final speakerCtrl = TextEditingController();
    final ok = await _showSimpleDialog(
      title: '学术报告打卡',
      fields: [
        ('报告主题', titleCtrl),
        ('主讲人 / 举办学院', speakerCtrl),
      ],
    );
    if (!ok || titleCtrl.text.trim().isEmpty) return;
    final now = DateTime.now();
    final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final hub = AppStore.instance.researchHub;
    hub.talks.insert(
      0,
      AcademicTalkEntry()
        ..id = generateId('talk')
        ..title = titleCtrl.text.trim()
        ..speaker = speakerCtrl.text.trim()
        ..dateText = date,
    );
    await AppStore.instance.saveResearchHub(hub);
  }

  Future<void> _addPracticeLog() async {
    final compCtrl = TextEditingController();
    final sumCtrl = TextEditingController();
    final expCtrl = TextEditingController(text: '0');
    final ok = await _showSimpleDialog(
      title: '新增企业实践与报销日志',
      fields: [
        ('实践单位 / 异地研究院', compCtrl),
        ('本周工程实践内容', sumCtrl),
        ('关联差旅/实验报销金额（元）', expCtrl),
      ],
    );
    if (!ok || sumCtrl.text.trim().isEmpty) return;
    final now = DateTime.now();
    final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final hub = AppStore.instance.researchHub;
    hub.practiceLogs.insert(
      0,
      PracticeLogItem()
        ..id = generateId('prac')
        ..dateText = date
        ..company = compCtrl.text.trim().isEmpty ? hub.baseName : compCtrl.text.trim()
        ..summary = sumCtrl.text.trim()
        ..expenseYuan = double.tryParse(expCtrl.text.trim()) ?? 0,
    );
    await AppStore.instance.saveResearchHub(hub);
  }

  Future<bool> _showSimpleDialog({
    required String title,
    required List<(String, TextEditingController)> fields,
  }) async {
    final res = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (ctx) => AlertDialog(
          title: title,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('保存'),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in fields) ...[
                HitTextField(controller: f.$2, hintText: f.$1),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return ListenableBuilder(
      listenable: AppStore.instance,
      builder: (context, _) {
        final hub = AppStore.instance.researchHub;
        final doneMilestones = hub.milestones.where((m) => m.completed).length;
        final totalExpense = hub.practiceLogs.fold<double>(0, (a, b) => a + b.expenseYuan);
        return PrismScaffold(
          bar: hitAppBar(context, title: '学术与科研中枢', leading: hitBackButton(context)),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              // 身份轨道选择
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '培养身份与进度总览',
                      style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final item in const [
                          ('master', '硕士'),
                          ('phd_academic', '学术博士'),
                          ('phd_special', '卓工专项/工程博'),
                        ])
                          GestureDetector(
                            onTap: () => _switchTrack(item.$1),
                            child: HitTag(
                              label: item.$2,
                              color: hub.track == item.$1 ? colorScheme.primary : colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '培养节点 $doneMilestones/${hub.milestones.length} · 学术报告 ${hub.talks.length}/${hub.targetTalks} 场 · 成果 ${hub.outputs.length} 项',
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 4 段切换
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final seg in const [
                    (0, '培养与盲审'),
                    (1, '投稿 DDL'),
                    (2, '学术报告'),
                    (3, '实践与报销'),
                  ])
                    GestureDetector(
                      onTap: () => setState(() => _tab = seg.$1),
                      child: HitTag(
                        label: seg.$2,
                        color: _tab == seg.$1 ? colorScheme.primary : colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              if (_tab == 0) ...[
                for (final m in hub.milestones) ...[
                  HitCard(
                    padding: const EdgeInsets.all(14),
                    child: GestureDetector(
                      onTap: () async {
                        m.completed = !m.completed;
                        await AppStore.instance.saveResearchHub(hub);
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.completed ? '✅' : '⬜', style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.title,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${m.stage} · ${m.dueText} · ${m.note}',
                                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                HitCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '盲审六项自查清单 & 开源论文模板',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _blindReviewChecklist.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${i + 1}. ${_blindReviewChecklist[i]}',
                            style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => openInAppBrowser(
                                  context, 'hithesis LaTeX 模板', 'https://github.com/dustincys/hithesis'),
                              child: const Text('hithesis 模板'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => openInAppBrowser(
                                  context, 'HIT Typst 模板', 'https://github.com/hit-typst/modern-hit-thesis'),
                              child: const Text('Typst 模板'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else if (_tab == 1) ...[
                FilledButton(onPressed: _addOutput, child: const Text('+ 新增论文 / 专利 / 返修 DDL')),
                const SizedBox(height: 10),
                if (hub.outputs.isEmpty)
                  HitCard(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '暂无成果记录，点击上方按钮添加投稿/返修/专利节点。',
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  )
                else
                  for (final o in hub.outputs) ...[
                    HitCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.title,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${o.venue} · 截止 ${o.deadline.isEmpty ? '待定' : o.deadline}',
                                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () async {
                              const order = ['drafting', 'submitted', 'rebuttal', 'accepted'];
                              o.stage = order[(order.indexOf(o.stage) + 1) % order.length];
                              await AppStore.instance.saveResearchHub(hub);
                            },
                            child: HitTag(
                              label: o.stage == 'rebuttal'
                                  ? '返修中'
                                  : (o.stage == 'submitted'
                                      ? '已投稿'
                                      : (o.stage == 'accepted' ? '已录用' : '撰写中')),
                              color: o.stage == 'accepted' ? hitGreen : colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ] else if (_tab == 2) ...[
                FilledButton(onPressed: _addTalk, child: const Text('+ 学术报告打卡')),
                const SizedBox(height: 10),
                for (final t in hub.talks) ...[
                  HitCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${t.dateText} · ${t.speaker}',
                          style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ] else ...[
                Row(
                  children: [
                    Expanded(child: FilledButton(onPressed: _addPracticeLog, child: const Text('+ 记一条实践/报销'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final md = ResearchHubState.exportPracticeMarkdown(hub.practiceLogs, hub.baseName);
                          Clipboard.setData(ClipboardData(text: md));
                          showHitToast(context, '已复制 Markdown 实践汇报到剪贴板', level: BannerLevel.success);
                        },
                        child: const Text('导出 Markdown'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                HitCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '累计实践记录 ${hub.practiceLogs.length} 条 · 关联报销合计 ¥${totalExpense.toStringAsFixed(2)}',
                    style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: colorScheme.primary),
                  ),
                ),
                const SizedBox(height: 8),
                for (final l in hub.practiceLogs) ...[
                  HitCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l.dateText} · ${l.company}',
                          style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.summary,
                          style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        if (l.expenseYuan > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '关联报销：¥${l.expenseYuan.toStringAsFixed(2)}',
                            style: AppTextStyle.caption2.of(context).copyWith(color: hitAmber),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
