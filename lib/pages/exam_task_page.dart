import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/smart_parser.dart';
import '../services/storage.dart';
import '../widgets/common.dart';

const _taskCategories = ['科研', '组会', '论文', '作业', '考试'];

const _smartExamples = [
  '下周三晚 18:30-20:15 诚意208 非线性振动闭卷考，座位18号，可带计算器',
  '本周五 13:45 格物504 课题组组会汇报仿真结果，准备PPT',
  '明天上午9点 正心楼212 现代振动理论考试，座位12号',
];

class ExamTaskPage extends StatefulWidget {
  const ExamTaskPage({super.key, this.initialSegment = 0, this.openSmart = false});

  final int initialSegment;
  final bool openSmart;

  @override
  State<ExamTaskPage> createState() => _ExamTaskPageState();
}

class _ExamTaskPageState extends State<ExamTaskPage> {
  late int _activeSegment = widget.initialSegment;
  late bool _showSmartPanel = widget.openSmart;

  final _smartController = TextEditingController();
  final _taskTitleController = TextEditingController();
  final _taskDueController = TextEditingController();
  final _taskNoteController = TextEditingController();
  final _examNameController = TextEditingController();
  final _examDateController = TextEditingController();
  final _examTimeController = TextEditingController();
  final _examLocationController = TextEditingController();
  final _examSeatController = TextEditingController();
  final _examNoteController = TextEditingController();

  bool _smartParsing = false;
  String _smartStatusTip = '';
  bool _smartUsedAi = false;
  String _newTaskCategory = '科研';
  bool _showAddTask = false;
  bool _showAddExam = false;

  @override
  void dispose() {
    _smartController.dispose();
    _taskTitleController.dispose();
    _taskDueController.dispose();
    _taskNoteController.dispose();
    _examNameController.dispose();
    _examDateController.dispose();
    _examTimeController.dispose();
    _examLocationController.dispose();
    _examSeatController.dispose();
    _examNoteController.dispose();
    super.dispose();
  }

  Future<void> _pasteSmartText() async {
    try {
      final data = await Clipboard.getData('text/plain');
      final txt = (data?.text ?? '').trim();
      if (!mounted) return;
      if (txt.isNotEmpty) {
        _smartController.text = txt;
        showHitToast(context, '已粘贴剪贴板文本', level: BannerLevel.success);
      } else {
        showHitToast(context, '剪贴板为空');
      }
    } catch (_) {
      showHitToast(context, '请手动粘贴文本到输入框');
    }
  }

  Future<void> _runSmartParse() async {
    final raw = _smartController.text.trim();
    if (raw.isEmpty) {
      showHitToast(context, '请先输入或粘贴一段通知文字', level: BannerLevel.warning);
      return;
    }
    if (_smartParsing) return;
    final store = AppStore.instance;
    setState(() {
      _smartParsing = true;
      _smartStatusTip = store.marketConfig.hasAiReady() ? '正在调用 BYOK AI 解析…' : '正在本地智能解析…';
    });
    try {
      final draft = await SmartScheduleParser.parseWithAiOrLocal(raw, store.marketConfig);
      if (!mounted) return;
      setState(() {
        _smartUsedAi = draft.usedAi;
        _smartStatusTip = draft.summaryTip;
        if (draft.kind == 'exam') {
          _activeSegment = 1;
          _examNameController.text = draft.title;
          _examDateController.text = draft.dateText;
          _examTimeController.text = draft.timeText;
          _examLocationController.text = draft.location;
          _examSeatController.text = draft.seat;
          _examNoteController.text = draft.note;
          _showAddExam = true;
          _showAddTask = false;
        } else {
          _activeSegment = 0;
          _taskTitleController.text = draft.title;
          _newTaskCategory = _taskCategories.contains(draft.category) ? draft.category : '科研';
          _taskDueController.text = [draft.dateText, draft.timeText].where((s) => s.isNotEmpty).join(' ');
          _taskNoteController.text =
              [draft.location, draft.note].where((s) => s.isNotEmpty).join(' · ');
          _showAddTask = true;
          _showAddExam = false;
        }
      });
      showHitToast(
        context,
        '${draft.usedAi ? 'AI 已解析' : '本地已解析'}并自动填入下方表单',
        level: BannerLevel.success,
      );
    } finally {
      if (mounted) setState(() => _smartParsing = false);
    }
  }

  Future<void> _addTask() async {
    final title = _taskTitleController.text.trim();
    if (title.isEmpty) {
      showHitToast(context, '请输入待办事项标题', level: BannerLevel.warning);
      return;
    }
    final store = AppStore.instance;
    final item = GradTaskItem(
      title: title,
      category: _newTaskCategory,
      dueText: _taskDueController.text.trim(),
      note: _taskNoteController.text.trim(),
    );
    await store.saveTasks([item, ...store.tasks]);
    if (!mounted) return;
    _taskTitleController.clear();
    _taskDueController.clear();
    _taskNoteController.clear();
    setState(() {
      _showAddTask = false;
      _showSmartPanel = false;
      _smartController.clear();
      _smartStatusTip = '';
    });
    showHitToast(context, '已添加待办', level: BannerLevel.success);
  }

  Future<void> _toggleTask(String id) async {
    final store = AppStore.instance;
    final next = store.tasks.map((t) {
      if (t.id == id) t.completed = !t.completed;
      return t;
    }).toList();
    await store.saveTasks(next);
  }

  Future<void> _deleteTask(String id) async {
    final store = AppStore.instance;
    await store.saveTasks(store.tasks.where((t) => t.id != id).toList());
  }

  Future<void> _addExam() async {
    final name = _examNameController.text.trim();
    if (name.isEmpty) {
      showHitToast(context, '请输入考试科目名称', level: BannerLevel.warning);
      return;
    }
    final dateText = _examDateController.text.trim();
    final parsed = DateTime.tryParse(dateText);
    final item = GradExamItem(
      courseName: name,
      dateText: dateText,
      timeText: _examTimeController.text.trim(),
      location: _examLocationController.text.trim(),
      seat: _examSeatController.text.trim(),
      note: _examNoteController.text.trim(),
      timestampMs: parsed?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
    );
    final store = AppStore.instance;
    await store.saveExams([item, ...store.exams]);
    if (!mounted) return;
    _examNameController.clear();
    _examDateController.clear();
    _examTimeController.clear();
    _examLocationController.clear();
    _examSeatController.clear();
    _examNoteController.clear();
    setState(() {
      _showAddExam = false;
      _showSmartPanel = false;
      _smartController.clear();
      _smartStatusTip = '';
    });
    showHitToast(context, '已保存考试安排', level: BannerLevel.success);
  }

  Future<void> _deleteExam(String id) async {
    final store = AppStore.instance;
    await store.saveExams(store.exams.where((e) => e.id != id).toList());
  }

  Future<void> _navigateExamLocation(String location) async {
    final building = HitCampusMap.matchBuilding(location);
    if (building == null) {
      showHitToast(context, '未匹配到对应的哈工大教学楼坐标', level: BannerLevel.warning);
      return;
    }
    final ok = await HitCampusMap.openNavigation(building, location);
    if (!ok && mounted) showHitToast(context, '无法打开地图应用', level: BannerLevel.warning);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final tasks = store.tasks;
        final exams = store.exams;
        final aiReady = store.marketConfig.hasAiReady();
        final unfinished = tasks.where((t) => !t.completed).length;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '待办与考试',
            leading: hitBackButton(context),
            actions: [
              TextButton(
                onPressed: () => setState(() => _showSmartPanel = !_showSmartPanel),
                child: const Text('✨ 速记'),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  onPressed: () => setState(() {
                    if (_activeSegment == 0) {
                      _showAddTask = !_showAddTask;
                    } else {
                      _showAddExam = !_showAddExam;
                    }
                  }),
                  child: Text(_activeSegment == 0 ? '+ 待办' : '+ 考试'),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SegTab(
                      label: '科研与学习待办 ($unfinished)',
                      active: _activeSegment == 0,
                      onTap: () => setState(() => _activeSegment = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SegTab(
                      label: '考试安排 (${exams.length})',
                      active: _activeSegment == 1,
                      onTap: () => setState(() => _activeSegment = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_showSmartPanel) ...[
                _buildSmartCard(context, aiReady),
                const SizedBox(height: 12),
              ],

              if (_activeSegment == 0) ...[
                if (_showAddTask) ...[
                  _buildAddTaskForm(context),
                  const SizedBox(height: 12),
                ],
                if (tasks.isEmpty)
                  HitCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        GlyphIcon(AppGlyphs.checkCircle, size: 30, color: colorScheme.onSurfaceVariant),
                        const SizedBox(height: 8),
                        Text(
                          '还没有待办事项',
                          style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '支持直接粘贴导师/课程群消息，自动提取截止时间与地点',
                          textAlign: TextAlign.center,
                          style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  )
                else
                  for (final task in tasks) ...[
                    Card(
                      radius: 18,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Checkbox(
                            value: task.completed,
                            onChanged: (_) => _toggleTask(task.id),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    HitTag(label: task.category, color: colorScheme.primary),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        task.title,
                                        style: AppTextStyle.subheadline
                                            .of(context, emphasized: true)
                                            .copyWith(
                                              color: task.completed
                                                  ? colorScheme.onSurfaceVariant
                                                  : colorScheme.onSurface,
                                              decoration: task.completed
                                                  ? TextDecoration.lineThrough
                                                  : TextDecoration.none,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (task.dueText.isNotEmpty || task.note.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (task.dueText.isNotEmpty) '截止：${task.dueText}',
                                      if (task.note.isNotEmpty) task.note,
                                    ].join(' · '),
                                    style: AppTextStyle.caption1
                                        .of(context)
                                        .copyWith(color: colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => _deleteTask(task.id),
                            child: const Text('删除'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ] else ...[
                if (_showAddExam) ...[
                  _buildAddExamForm(context),
                  const SizedBox(height: 12),
                ],
                if (exams.isEmpty)
                  HitCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        GlyphIcon(AppGlyphs.target, size: 30, color: colorScheme.onSurfaceVariant),
                        const SizedBox(height: 8),
                        Text(
                          '暂无登记考试',
                          style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '可一键粘贴学院或课程群的考试通知，自动填入科目、考场与座位号',
                          textAlign: TextAlign.center,
                          style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  )
                else
                  for (final exam in exams) ...[
                    Card(
                      radius: 18,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  exam.courseName,
                                  style: AppTextStyle.subheadline
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [exam.dateText, exam.timeText].where((s) => s.isNotEmpty).join(' '),
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.primary),
                                ),
                                if (exam.location.isNotEmpty ||
                                    exam.seat.isNotEmpty ||
                                    exam.note.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      exam.location,
                                      if (exam.seat.isNotEmpty) '座位：${exam.seat}',
                                      exam.note,
                                    ].where((s) => s.isNotEmpty).join(' · '),
                                    style: AppTextStyle.caption1
                                        .of(context)
                                        .copyWith(color: colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (exam.location.isNotEmpty &&
                                  HitCampusMap.matchBuilding(exam.location) != null)
                                GestureDetector(
                                  onTap: () => _navigateExamLocation(exam.location),
                                  child: HitTag(label: '📍 导航', color: colorScheme.primary),
                                ),
                              TextButton(
                                onPressed: () => _deleteExam(exam.id),
                                child: const Text('删除'),
                              ),
                            ],
                          ),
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

  Widget _buildSmartCard(BuildContext context, bool aiReady) {
    final colorScheme = context.colorScheme;
    return HitCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '✨ 一句话智能录入',
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.primary),
                ),
              ),
              HitTag(label: aiReady ? 'BYOK AI + 本地双引擎' : '零 Key 本地规则引擎', color: colorScheme.primary),
            ],
          ),
          const SizedBox(height: 10),
          HitTextField(
            controller: _smartController,
            hintText: '粘贴导师/课程群考试或组会通知（例如：下周三晚 18:30 诚意208 非线性振动闭卷考，座位18号）',
            maxLines: 3,
            autofocus: widget.openSmart,
          ),
          const SizedBox(height: 8),
          for (final ex in _smartExamples)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GestureDetector(
                onTap: () => setState(() => _smartController.text = ex),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: ShapeDecoration(
                    color: SurfaceLevel.block.colorOf(colorScheme),
                    shape: AppShape.all(10),
                  ),
                  child: Text(
                    '试一试：$ex',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          if (_smartStatusTip.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '${_smartUsedAi ? '🤖' : '⚡'} $_smartStatusTip',
              style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.primary),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton(
                onPressed: _pasteSmartText,
                child: const Text('粘贴'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _smartParsing ? null : _runSmartParse,
                  child: Text(_smartParsing ? '解析中…' : '✨ 智能解析并填充'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddTaskForm(BuildContext context) {
    final colorScheme = context.colorScheme;
    return HitCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '新增科研 / 学习待办',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final cat in _taskCategories)
                GestureDetector(
                  onTap: () => setState(() => _newTaskCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: ShapeDecoration(
                      color: _newTaskCategory == cat
                          ? colorScheme.primary
                          : SurfaceLevel.block.colorOf(colorScheme),
                      shape: AppShape.all(12),
                    ),
                    child: Text(
                      cat,
                      style: AppTextStyle.caption1.of(context).copyWith(
                            color: _newTaskCategory == cat
                                ? colorScheme.onPrimary
                                : colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          HitTextField(controller: _taskTitleController, hintText: '标题（例如：非线性振动大作业 / 组会 PPT）'),
          const SizedBox(height: 8),
          HitTextField(controller: _taskDueController, hintText: '截止日期（选填，例如：2026-12-20 18:00）'),
          const SizedBox(height: 8),
          HitTextField(controller: _taskNoteController, hintText: '备注 / 地点（选填）'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _showAddTask = false),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(onPressed: _addTask, child: const Text('保存待办')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddExamForm(BuildContext context) {
    final colorScheme = context.colorScheme;
    return HitCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '登记研究生考试',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          HitTextField(controller: _examNameController, hintText: '科目名称（例如：高等结构动力学）'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: HitTextField(controller: _examDateController, hintText: '日期 2026-12-25'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HitTextField(controller: _examTimeController, hintText: '时间 08:30-10:30'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: HitTextField(controller: _examLocationController, hintText: '地点（如：正心212）'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HitTextField(controller: _examSeatController, hintText: '座位号（选填）'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          HitTextField(controller: _examNoteController, hintText: '备注（如：闭卷，可带计算器）'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _showAddExam = false),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(onPressed: _addExam, child: const Text('保存考试')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegTab extends StatelessWidget {
  const _SegTab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: active ? colorScheme.primary : SurfaceLevel.card.colorOf(colorScheme),
          shape: AppShape.all(14),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.footnote
              .of(context, emphasized: active)
              .copyWith(color: active ? colorScheme.onPrimary : colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
