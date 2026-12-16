import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import 'common.dart';

/// 课程详情底部弹层：多档停靠、拖动、甩动关闭，液体玻璃材质。
Future<void> showCourseDetail(BuildContext context, Course course) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _CourseSheet(course: course),
  );
}

class _CourseSheet extends StatelessWidget {
  const _CourseSheet({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tone = course.color;
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: ShapeDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.18),
                shape: AppShape.all(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: tone.withValues(alpha: 0.16),
                  shape: AppShape.all(18),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Center(
                    child: GlyphIcon(AppGlyphs.clock, size: 28, color: tone),
                  ),
                ),
              ),
              const SizedBox(width: 14),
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
                      '${course.teacher} · ${course.room}',
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Surface(
            color: SurfaceLevel.card.colorOf(colorScheme),
            shape: AppShape.all(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _InfoRow(
                    icon: AppGlyphs.clock,
                    label: '上课时间',
                    value: '${weekdayName(course.weekday)} ${course.periodsText} · ${course.timeRange}',
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(
                    icon: AppGlyphs.locate,
                    label: '上课地点',
                    value: course.room,
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(
                    icon: AppGlyphs.account,
                    label: '授课教师',
                    value: course.teacher,
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(
                    icon: AppGlyphs.requests,
                    label: '授课周次',
                    value: '${course.weeks} · ${course.credits.toStringAsFixed(1)} 学分',
                  ),
                ],
              ),
            ),
          ),
          if (course.note.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlyphIcon(AppGlyphs.info, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    course.note,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const GlyphIcon(AppGlyphs.clock, size: 18),
                  label: const Text('加入提醒'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const GlyphIcon(AppGlyphs.check, size: 18),
                  label: const Text('知道了'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Glyph icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlyphIcon(icon, size: 19, color: colorScheme.primary),
        const SizedBox(width: 10),
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
        ),
      ],
    );
  }
}
