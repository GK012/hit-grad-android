import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../icons/app_glyphs.dart';
import '../widgets/common.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final _done = <String>{};

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final firstExam = sampleExams.first;

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '考试与待办',
        actions: [
          IconButton(
            tooltip: '新建待办',
            onPressed: () {
              BannerHost.maybeOf(
                context,
              )?.show('已新建一条待办（原型）', level: BannerLevel.success);
            },
            icon: const GlyphIcon(AppGlyphs.add),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
        children: [
          // 最近考试倒计时 hero
          Card(
            fill: colorScheme.primary,
            radius: 28,
            padding: const EdgeInsets.all(20),
            onPressed: () => _showExamDetail(context, firstExam),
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
                        child: Text(
                          '最近一场考试',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onPrimary),
                        ),
                      ),
                    ),
                    const Spacer(),
                    GlyphIcon(
                      AppGlyphs.target,
                      size: 20,
                      color: colorScheme.onPrimary.withValues(alpha: 0.9),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${firstExam.daysLeft}',
                      style: AppTextStyle.display
                          .of(context, emphasized: true)
                          .copyWith(
                            color: colorScheme.onPrimary,
                            fontSize: 48,
                          ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '天后开考',
                        style: AppTextStyle.headline
                            .of(context)
                            .copyWith(
                              color: colorScheme.onPrimary.withValues(
                                alpha: 0.85,
                              ),
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  firstExam.name,
                  style: AppTextStyle.title3
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  '${firstExam.date} ${firstExam.time} · ${firstExam.room} · 座位 ${firstExam.seat}',
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(
                        color: colorScheme.onPrimary.withValues(alpha: 0.82),
                      ),
                ),
              ],
            ),
          ),

          SectionHeader(
            title: '考试安排',
            subtitle: '共 ${sampleExams.length} 场 · 均为闭卷',
          ),
          for (final exam in sampleExams) ...[
            _ExamCard(exam: exam, onTap: () => _showExamDetail(context, exam)),
            const SizedBox(height: 10),
          ],

          SectionHeader(
            title: '待办清单',
            subtitle:
                '已完成 ${_done.length}/${sampleTodos.length} · 点击左侧方框勾选',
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
                  _TodoRow(
                    todo: todo,
                    done: _done.contains(todo.id),
                    onToggle: () => setState(() {
                      if (!_done.add(todo.id)) _done.remove(todo.id);
                    }),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: GlassPill(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlyphIcon(
                    AppGlyphs.sparkle,
                    size: 15,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '试试左上角的按压回弹与墨水粒子',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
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

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, required this.onTap});

  final ExamItem exam;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Card(
      onPressed: onTap,
      radius: 22,
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              shape: AppShape.all(16),
            ),
            child: SizedBox(
              width: 52,
              height: 54,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${exam.date.substring(5, 7)}月',
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.primary),
                  ),
                  Text(
                    exam.date.substring(8, 10),
                    style: AppTextStyle.title3
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.primary, height: 1.1),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exam.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.headline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  '${exam.time} · ${exam.room} · ${exam.seat}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          HitTag(label: '${exam.daysLeft}天', color: colorScheme.primary),
        ],
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.todo, required this.done, required this.onToggle});

  final TodoItem todo;
  final bool done;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(18),
      onPressed: onToggle,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 24,
            height: 24,
            decoration: ShapeDecoration(
              color: done
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              shape: AppShape.all(8),
            ),
            child: done
                ? GlyphIcon(AppGlyphs.check, size: 15, color: colorScheme.onPrimary)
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
                        color: done
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                        decoration: done
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${todo.subtitle} · ${todo.due}',
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          HitTag(label: todo.tag, color: colorScheme.primary),
        ],
      ),
    );
  }
}

Future<void> _showExamDetail(BuildContext context, ExamItem exam) {
  return showFloatingDialog<void>(
    context: context,
    child: AlertDialog(
      title: exam.name,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('知道了'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('日期：${exam.date}'),
          const SizedBox(height: 6),
          Text('时间：${exam.time}'),
          const SizedBox(height: 6),
          Text('地点：${exam.room}'),
          const SizedBox(height: 6),
          Text('座位：${exam.seat}'),
          const SizedBox(height: 10),
          Text('距离考试还有 ${exam.daysLeft} 天，记得提前 15 分钟到场。'),
        ],
      ),
    ),
  );
}
