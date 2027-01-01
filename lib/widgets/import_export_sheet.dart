import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../services/storage.dart';
import '../services/time_utils.dart';
import 'common.dart';

/// mode: 'ics' | 'json'
Future<void> showImportTextSheet(BuildContext context, {required String mode}) {
  return showSheet<void>(
    context: context,
    builder: (sheetContext) => _ImportTextSheet(mode: mode),
  );
}

class _ImportTextSheet extends StatefulWidget {
  const _ImportTextSheet({required this.mode});

  final String mode;

  @override
  State<_ImportTextSheet> createState() => _ImportTextSheetState();
}

class _ImportTextSheetState extends State<_ImportTextSheet> {
  final _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData('text/plain');
      final txt = data?.text ?? '';
      if (!mounted) return;
      if (txt.trim().isNotEmpty) {
        _controller.text = txt;
        showHitToast(context, '已粘贴剪贴板内容', level: BannerLevel.success);
      } else {
        showHitToast(context, '剪贴板为空');
      }
    } catch (_) {
      if (mounted) showHitToast(context, '请手动粘贴文本到输入框');
    }
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      showHitToast(context, '请先粘贴需要导入的内容', level: BannerLevel.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.mode == 'ics') {
        final tt = GradTimeUtils.importFromIcs(raw, 'ICS 导入课表');
        if (tt.courses.isEmpty) {
          showHitToast(context, '未识别到有效的 VEVENT 课程记录', level: BannerLevel.warning);
          setState(() => _busy = false);
          return;
        }
        await AppStore.instance.upsertTimetable(
          tt,
          setActive: true,
          historyAction: 'ICS 导入课表',
        );
        if (!mounted) return;
        final nav = Navigator.of(context);
        showHitToast(context, '成功导入 ICS 课表（${tt.courses.length} 门课程）', level: BannerLevel.success);
        nav.maybePop();
      } else {
        final summary = await AppStore.instance.importSafeBackupJson(raw);
        if (!mounted) return;
        final nav = Navigator.of(context);
        showHitToast(context, summary, level: BannerLevel.success);
        nav.maybePop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showHitToast(context, '解析失败：$e', level: BannerLevel.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isIcs = widget.mode == 'ics';
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HitSheetGrabber(),
            const SizedBox(height: 16),
            Text(
              isIcs ? '导入标准 ICS 课表文本' : '从安全 JSON 备份恢复',
              style: AppTextStyle.title3
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              isIcs
                  ? '支持粘贴任意标准 VCALENDAR / VEVENT 格式文本，自动识别课程、教室与周次。'
                  : '粘贴此前通过「导出安全 JSON 备份」生成的文本，即可恢复课表、待办、考试与主题。',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.45),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: SingleChildScrollView(
                child: HitTextField(
                  controller: _controller,
                  maxLines: 8,
                  hintText: isIcs
                      ? '在此粘贴 BEGIN:VCALENDAR ... END:VCALENDAR'
                      : '在此粘贴 JSON 备份文本',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  onPressed: _paste,
                  child: const Text('粘贴剪贴板'),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _confirm,
                  child: Text(_busy ? '解析中…' : '确认导入'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
