import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/eas_config.dart';
import '../services/friend_protocol.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class FriendTimetablePage extends StatefulWidget {
  const FriendTimetablePage({super.key});

  @override
  State<FriendTimetablePage> createState() => _FriendTimetablePageState();
}

class _FriendTimetablePageState extends State<FriendTimetablePage> {
  final Set<String> _checkedIds = {};
  bool _initializedChecked = false;
  int _week = 1;
  bool _weekInitialized = false;
  FriendSlot? _selectedSlot;

  SharedTimetable? _buildOwnTable(AppStore store) {
    final tt = store.activeTimetable;
    if (tt == null || tt.courses.isEmpty) return null;
    final nick = store.appearance.nickname.trim().isNotEmpty
        ? store.appearance.nickname.trim()
        : (store.session?.studentName.trim().isNotEmpty == true ? store.session!.studentName.trim() : '我');
    try {
      return GradFriendProtocol.fromGradTimetable(tt, nick, full: true);
    } catch (_) {
      return null;
    }
  }

  Future<void> _showShareSheet() async {
    final store = AppStore.instance;
    final tt = store.activeTimetable;
    if (tt == null || tt.courses.isEmpty) {
      showHitToast(context, '请先导入或添加课表后再生成分享口令', level: BannerLevel.warning);
      return;
    }
    final defaultNick = store.appearance.nickname.trim().isNotEmpty
        ? store.appearance.nickname.trim()
        : (store.session?.studentName.trim().isNotEmpty == true ? store.session!.studentName.trim() : '我');
    final nickCtrl = TextEditingController(text: defaultNick);
    var shareFull = false;
    var generatedToken = '';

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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '生成 HITA1 课表分享口令',
                          style: AppTextStyle.title3.of(ctx, emphasized: true).copyWith(color: cs.onSurface),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).maybePop(),
                        icon: const GlyphIcon(AppGlyphs.close, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '兼容 HITA NEXT 与鸿蒙/安卓版工大研助手，默认仅分享忙闲时间段，保护具体课程隐私。',
                    style: AppTextStyle.caption1.of(ctx).copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  HitTextField(controller: nickCtrl, hintText: '分享昵称（如：张三）'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '包含课程名称与教室',
                          style: AppTextStyle.footnote.of(ctx).copyWith(color: cs.onSurface),
                        ),
                      ),
                      Switch(
                        value: shareFull,
                        onChanged: (v) => setModal(() {
                          shareFull = v;
                          generatedToken = '';
                        }),
                      ),
                    ],
                  ),
                  if (generatedToken.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: ShapeDecoration(
                        color: SurfaceLevel.block.colorOf(cs),
                        shape: AppShape.all(12),
                      ),
                      child: Text(
                        generatedToken,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption2.of(ctx).copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        try {
                          final shared = GradFriendProtocol.fromGradTimetable(
                            tt,
                            nickCtrl.text.trim().isEmpty ? '我' : nickCtrl.text.trim(),
                            full: shareFull,
                          );
                          final tok = GradFriendCodec.encode(shared);
                          setModal(() => generatedToken = tok);
                          Clipboard.setData(ClipboardData(text: tok));
                          showHitToast(context, '已生成并复制 HITA1 课表口令，可直接发给好友', level: BannerLevel.success);
                        } catch (e) {
                          showHitToast(context, e.toString(), level: BannerLevel.error);
                        }
                      },
                      child: Text(generatedToken.isEmpty ? '生成并复制 HITA1 口令' : '重新复制口令'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    disposeControllersAfterSheet([nickCtrl]);
  }

  Future<void> _showImportSheet() async {
    final msgCtrl = TextEditingController();
    final aliasCtrl = TextEditingController();

    await showSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final cs = sheetCtx.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(sheetCtx).bottom),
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
                        '导入好友课表口令',
                        style: AppTextStyle.title3.of(sheetCtx, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).maybePop(),
                      icon: const GlyphIcon(AppGlyphs.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                HitTextField(
                  controller: msgCtrl,
                  hintText: '在此粘贴包含 HITA1: 的消息或口令',
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                HitTextField(
                  controller: aliasCtrl,
                  hintText: '备注名称（留空则使用对方昵称）',
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) msgCtrl.text = data!.text!;
                      },
                      child: const Text('粘贴'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(sheetCtx).maybePop(),
                      child: const Text('取消'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        try {
                          final tok = GradFriendCodec.extractToken(msgCtrl.text);
                          final table = GradFriendCodec.decode(tok);
                          final nick = aliasCtrl.text.trim().isNotEmpty ? aliasCtrl.text.trim() : table.nickname;
                          final entry = SavedFriendEntry(
                            token: tok,
                            nickname: nick,
                            shareId: table.shareId,
                            importedAt: DateTime.now().millisecondsSinceEpoch,
                            table: table,
                          );
                          final store = AppStore.instance;
                          final next = [
                            entry,
                            ...store.friendEntries.where((e) => e.shareId != entry.shareId),
                          ];
                          await store.saveFriendEntries(next);
                          _checkedIds.add(entry.shareId);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).maybePop();
                          if (mounted) {
                            setState(() => _selectedSlot = null);
                            showHitToast(context, '已导入好友「$nick」课表', level: BannerLevel.success);
                          }
                        } catch (e) {
                          if (mounted) {
                            showHitToast(context, e is FormatException ? e.message : '导入失败', level: BannerLevel.error);
                          }
                        }
                      },
                      child: const Text('确认导入'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([msgCtrl, aliasCtrl]);
  }

  Future<void> _scheduleGroupStudy(
    FriendSlot slot,
    List<FriendSlot> run,
    List<String> friendNames,
  ) async {
    final store = AppStore.instance;
    final tt = store.activeTimetable;
    if (tt == null) {
      showHitToast(context, '请先导入课表后再安排日程', level: BannerLevel.warning);
      return;
    }
    const dayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final startP = run.isNotEmpty ? run.first.period : slot.period;
    final endP = run.isNotEmpty ? run.last.period : slot.period;
    final count = (endP - startP + 1).clamp(1, 13 - startP);
    final membersLabel = friendNames.isEmpty
        ? '同门'
        : (friendNames.length <= 2
            ? friendNames.join('、')
            : '${friendNames.take(2).join('、')}等${friendNames.length}人');
    final title = '共同自习/讨论（$membersLabel）';
    final course = GradCourse(
      name: title,
      classroom: '图书馆/研讨室',
      teacher: membersLabel,
      courseProperty: '共同日程',
      dayOfWeek: slot.day,
      beginSection: startP,
      sectionCount: count,
      weeks: [_week],
      colorIndex: tt.courses.length % coursePalette.length,
      manual: true,
    );
    tt.courses.add(course);
    tt.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await store.upsertTimetable(
      tt,
      preserveOldManual: false,
      historyAction: '发起共同自习',
    );
    final clockRange = run.isNotEmpty
        ? '${GradFriendProtocol.formatClock(run.first.from)}–${GradFriendProtocol.formatClock(run.last.to)}'
        : '${GradFriendProtocol.formatClock(slot.from)}–${GradFriendProtocol.formatClock(slot.to)}';
    final invite =
        '【约自习/讨论】第$_week周 ${dayNames[slot.day - 1]} 第$startP-$endP节（$clockRange），$membersLabel 全员空闲，一起约一下？';
    await Clipboard.setData(ClipboardData(text: invite));
    if (mounted) {
      showHitToast(
        context,
        '已写入第$_week周课表，并复制邀请文案到剪贴板',
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _removeFriend(SavedFriendEntry entry) async {
    final ok = await showHitConfirm(
      context,
      title: '移除好友课表',
      message: '确认移除好友「${entry.nickname}」的课表记录？',
      confirmText: '移除',
      destructive: true,
    );
    if (!ok) return;
    final store = AppStore.instance;
    final next = store.friendEntries.where((e) => e.shareId != entry.shareId).toList();
    _checkedIds.remove(entry.shareId);
    await store.saveFriendEntries(next);
    if (mounted) setState(() => _selectedSlot = null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final store = AppStore.instance;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final friends = store.friendEntries;
        if (!_initializedChecked) {
          _checkedIds.addAll(friends.map((e) => e.shareId));
          _initializedChecked = true;
        }
        final ownTable = _buildOwnTable(store);
        final totalWeeks = ownTable != null ? GradFriendProtocol.weekCount(ownTable) : 20;
        if (!_weekInitialized && ownTable != null) {
          _week = GradFriendProtocol.weekOf(ownTable);
          _weekInitialized = true;
        }
        _week = _week.clamp(1, totalWeeks);

        final activeFriends = friends
            .where((e) => _checkedIds.contains(e.shareId))
            .map((e) => SharedTimetable(
                  shareId: e.table.shareId,
                  nickname: e.nickname,
                  mode: e.table.mode,
                  timetableName: e.table.timetableName,
                  termName: e.table.termName,
                  startMillis: e.table.startMillis,
                  endMillis: e.table.endMillis,
                  periods: e.table.periods,
                  courses: e.table.courses,
                  occurrences: e.table.occurrences,
                ))
            .toList();

        final slots = ownTable != null
            ? GradFriendProtocol.compareWeek(ownTable, activeFriends, _week)
            : <FriendSlot>[];
        final freeCount = slots.where((s) => s.free).length;

        return PrismScaffold(
          bar: hitAppBar(
            context,
            title: '好友课表与共同空闲',
            leading: hitBackButton(context),
            actions: [
              TextButton(onPressed: _showShareSheet, child: const Text('分享')),
              FilledButton(onPressed: _showImportSheet, child: const Text('导入')),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(14, topInset + 4, 14, 60),
            children: [
              // Section 1: Members Card
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '对比成员（我 + ${activeFriends.length} 位好友）',
                            style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: cs.onSurface),
                          ),
                        ),
                        if (ownTable != null)
                          Text(
                            '本周共同空闲 $freeCount 节',
                            style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: hitGreen),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (friends.isEmpty)
                      Text(
                        '点击右上角「导入」粘贴同学分享的 HITA1 课表口令，或点「分享」把你的忙闲时段发给同门约饭/约讨论室。',
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant, height: 1.5),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in friends)
                            _FriendChip(
                              name: f.nickname,
                              checked: _checkedIds.contains(f.shareId),
                              onToggle: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (_checkedIds.contains(f.shareId)) {
                                    _checkedIds.remove(f.shareId);
                                  } else {
                                    _checkedIds.add(f.shareId);
                                  }
                                  _selectedSlot = null;
                                });
                              },
                              onRemove: () => _removeFriend(f),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Section 2: Matrix Card
              if (ownTable == null)
                HitCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        '当前尚无可用课表',
                        style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '请先在「课表」页导入教务课表或启用示例数据后，再与好友对比共同空闲时段。',
                        textAlign: TextAlign.center,
                        style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              else
                HitCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: _week > 1
                                ? () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _week--;
                                      _selectedSlot = null;
                                    });
                                  }
                                : null,
                            icon: const GlyphIcon(AppGlyphs.chevronBack, size: 16),
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                '第 $_week 周 / 共 $totalWeeks 周',
                                style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _week < totalWeeks
                                ? () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _week++;
                                      _selectedSlot = null;
                                    });
                                  }
                                : null,
                            icon: const GlyphIcon(AppGlyphs.chevronForward, size: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegendChip(badge: '空', label: '全员空闲', color: hitGreen),
                          const SizedBox(width: 12),
                          _LegendChip(badge: '忙', label: '有人有课', color: cs.onSurfaceVariant),
                          const SizedBox(width: 12),
                          _LegendChip(badge: '?', label: '超出日期', color: hitAmber),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Weekday header
                      Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Center(
                              child: Text('节', style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant)),
                            ),
                          ),
                          for (final d in const ['一', '二', '三', '四', '五', '六', '日'])
                            Expanded(
                              child: Center(
                                child: Text(
                                  d,
                                  style: AppTextStyle.caption1.of(context, emphasized: true).copyWith(color: cs.onSurface),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // 12 rows x 7 cols
                      for (var p = 1; p <= ownTable.periods.length; p++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 28,
                                child: Center(
                                  child: Text(
                                    '$p',
                                    style: AppTextStyle.caption2.of(context).copyWith(color: cs.onSurfaceVariant),
                                  ),
                                ),
                              ),
                              for (var day = 1; day <= 7; day++)
                                Expanded(
                                  child: Builder(
                                    builder: (context) {
                                      final slot = slots[(day - 1) * ownTable.periods.length + (p - 1)];
                                      final selected = _selectedSlot != null &&
                                          _selectedSlot!.day == slot.day &&
                                          _selectedSlot!.period == slot.period;
                                      Color bg;
                                      Color fg;
                                      String label;
                                      if (slot.free) {
                                        bg = hitGreen.withValues(alpha: 0.16);
                                        fg = hitGreen;
                                        label = '空';
                                      } else if (slot.busy.isNotEmpty) {
                                        bg = SurfaceLevel.block.colorOf(cs);
                                        fg = cs.onSurfaceVariant;
                                        label = '${slot.busy.length}';
                                      } else {
                                        bg = hitAmber.withValues(alpha: 0.16);
                                        fg = hitAmber;
                                        label = '?';
                                      }
                                      return GestureDetector(
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _selectedSlot = slot);
                                        },
                                        child: Container(
                                          height: 28,
                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: bg,
                                            borderRadius: BorderRadius.circular(7),
                                            border: selected
                                                ? Border.all(color: hitPrimaryText(context), width: 1.5)
                                                : null,
                                          ),
                                          child: Text(
                                            label,
                                            style: AppTextStyle.caption2.of(context, emphasized: true).copyWith(color: fg),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

              // Section 3: Selected Slot Detail Card
              if (_selectedSlot != null && ownTable != null) ...[
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final s = _selectedSlot!;
                    const dayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
                    final run = s.free ? GradFriendProtocol.consecutiveFree(slots, s) : const <FriendSlot>[];
                    return HitCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '第 $_week 周 · ${dayNames[s.day - 1]} 第 ${s.period} 节',
                                style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: cs.onSurface),
                              ),
                              const Spacer(),
                              Text(
                                '${GradFriendProtocol.formatClock(s.from)}–${GradFriendProtocol.formatClock(s.to)}',
                                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (s.free) ...[
                            Text(
                              run.length > 1
                                  ? '全员共同空闲（可连排第 ${run.first.period}–${run.last.period} 节，'
                                      '${GradFriendProtocol.formatClock(run.first.from)}–${GradFriendProtocol.formatClock(run.last.to)}）'
                                  : '全员共同空闲，适合约讨论或共同自习',
                              style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: hitGreen),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => _scheduleGroupStudy(
                                      s,
                                      run,
                                      activeFriends.map((e) => e.nickname).toList(),
                                    ),
                                    child: const Text('发起自习并入课表'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => openInAppBrowser(
                                      context,
                                      '本部场地课表',
                                      GradEasUrls.gcourseClassroomPage,
                                    ),
                                    child: const Text('查空教室'),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            if (s.busy.isNotEmpty)
                              Text(
                                '有课成员：${s.busy.join('、')}',
                                style: AppTextStyle.footnote.of(context).copyWith(color: cs.onSurface),
                              ),
                            for (final d in s.details) ...[
                              const SizedBox(height: 4),
                              Text(
                                '• $d',
                                style: AppTextStyle.caption1.of(context).copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                            if (s.unknown.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '超出课表日期范围：${s.unknown.join('、')}',
                                style: AppTextStyle.caption1.of(context).copyWith(color: hitAmber),
                              ),
                            ],
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FriendChip extends StatelessWidget {
  const _FriendChip({
    required this.name,
    required this.checked,
    required this.onToggle,
    required this.onRemove,
  });

  final String name;
  final bool checked;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final fill = checked ? hitPrimaryFill(context) : SurfaceLevel.block.colorOf(cs);
    final fg = checked ? const Color(0xFFFFFFFF) : cs.onSurface;
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 6, top: 5, bottom: 5),
      decoration: ShapeDecoration(color: fill, shape: AppShape.all(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onToggle,
            child: Text(
              name,
              style: AppTextStyle.caption1.of(context, emphasized: checked).copyWith(color: fg),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: GlyphIcon(AppGlyphs.close, size: 13, color: fg.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.badge, required this.label, required this.color});

  final String badge;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(badge, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyle.caption2.of(context).copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
