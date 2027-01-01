import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/models.dart';
import '../icons/app_glyphs.dart';
import '../services/eas_service.dart';
import '../services/storage.dart';
import '../services/time_utils.dart';
import '../widgets/common.dart';
import 'eas_web_bridge_page.dart';
import 'login_page.dart';

class ImportTimetablePage extends StatefulWidget {
  const ImportTimetablePage({super.key});

  @override
  State<ImportTimetablePage> createState() => _ImportTimetablePageState();
}

class _ImportTimetablePageState extends State<ImportTimetablePage> {
  bool _loading = true;
  bool _importing = false;
  List<GradTerm> _terms = [];
  int _selectedTermIdx = 0;
  int _startTimeMs = 0;
  String _statusMsg = '';
  String _errorMsg = '';
  bool _needRelogin = false;

  GradSession? get _session => AppStore.instance.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSessionAndTerms());
  }

  static List<GradTerm> _fallbackTerms() {
    final now = DateTime.now();
    final y = now.year;
    final m = now.month;
    final list = <GradTerm>[];
    GradTerm makeTerm(int yearStart, String code, bool isCurrent) {
      final yearCode = '$yearStart-${yearStart + 1}';
      final season = code == '1' ? '秋' : (code == '2' ? '春' : '夏');
      return GradTerm.create(yearCode, code, '$yearCode学年 $season季学期', isCurrent);
    }

    if (m >= 8) {
      list.add(makeTerm(y, '1', true));
      list.add(makeTerm(y - 1, '2', false));
      list.add(makeTerm(y - 1, '1', false));
    } else if (m >= 2) {
      list.add(makeTerm(y - 1, '2', true));
      list.add(makeTerm(y - 1, '1', false));
      list.add(makeTerm(y, '1', false));
    } else {
      list.add(makeTerm(y - 1, '1', true));
      list.add(makeTerm(y - 1, '2', false));
      list.add(makeTerm(y - 2, '2', false));
    }
    return list;
  }

  Future<void> _loadSessionAndTerms() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _errorMsg = '';
      _needRelogin = false;
      _statusMsg = '';
    });
    final session = _session;
    if (session == null || !session.isLoggedIn()) {
      if (mounted) {
        setState(() {
          _loading = false;
          _needRelogin = true;
          _errorMsg = '尚未登录本部研究生教务系统';
        });
      }
      return;
    }
    try {
      final terms = await GradEasService.fetchTerms(session);
      await AppStore.instance.saveSession(session);
      if (!mounted) return;
      final idx = terms.indexWhere((t) => t.isCurrent);
      setState(() {
        _terms = terms;
        _selectedTermIdx = idx >= 0 ? idx : 0;
        final cur = _selectedTerm();
        _startTimeMs = cur != null ? GradTimeUtils.defaultTermStartMs(cur.getCode()) : GradTimeUtils.mondayMsOf(DateTime.now().millisecondsSinceEpoch);
      });
    } on GradEasError catch (e) {
      if (!mounted) return;
      if (e.kind == GradEasErrorKind.yjsglExpired) {
        setState(() {
          _needRelogin = true;
          _terms = [];
          _errorMsg = e.message.isNotEmpty ? e.message : '研究生系统登录已过期，请重新登录后再导入课表';
        });
      } else {
        final fallback = _fallbackTerms();
        setState(() {
          _terms = fallback;
          _selectedTermIdx = 0;
          _startTimeMs = GradTimeUtils.defaultTermStartMs(fallback[0].getCode());
          if (e.kind == GradEasErrorKind.gcourseBridgeNeeded) {
            _statusMsg = '已启用默认学期：若直连受 VPN 限制，将自动通过网页通道同步课表';
          } else {
            _errorMsg = '${e.message}（已提供默认学期，可直接重试、走网页通道或重新登录）';
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      final fallback = _fallbackTerms();
      setState(() {
        _terms = fallback;
        _selectedTermIdx = 0;
        _startTimeMs = GradTimeUtils.defaultTermStartMs(fallback[0].getCode());
        _errorMsg = '学期加载失败：$e（已提供默认学期，可直接重试或重新登录）';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  GradTerm? _selectedTerm() {
    if (_selectedTermIdx < 0 || _selectedTermIdx >= _terms.length) return null;
    return _terms[_selectedTermIdx];
  }

  Future<void> _pickTerm() async {
    if (_terms.isEmpty || _importing) return;
    final picked = await showSheet<int>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = sheetContext.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              const HitSheetGrabber(),
              const SizedBox(height: 14),
              Text(
                '选择导入学期',
                style: AppTextStyle.title3
                    .of(sheetContext, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < _terms.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    onPressed: () => Navigator.of(sheetContext).pop(i),
                    radius: 16,
                    fill: i == _selectedTermIdx
                        ? colorScheme.primary.withValues(alpha: 0.14)
                        : null,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _terms[i].name,
                                style: AppTextStyle.subheadline
                                    .of(sheetContext, emphasized: true)
                                    .copyWith(color: colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '学期代码：${_terms[i].getCode()}',
                                style: AppTextStyle.caption1
                                    .of(sheetContext)
                                    .copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (i == _selectedTermIdx)
                          HitTag(label: '已选', color: colorScheme.primary),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null && picked >= 0 && picked < _terms.length) {
      setState(() {
        _selectedTermIdx = picked;
        _startTimeMs = GradTimeUtils.defaultTermStartMs(_terms[picked].getCode());
      });
    }
  }

  Future<void> _pickStartDate() async {
    if (_importing) return;
    final controller = TextEditingController(text: GradTimeUtils.formatDateYMD(_startTimeMs));
    final picked = await showSheet<DateTime>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = sheetContext.colorScheme;
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.viewInsetsOf(sheetContext).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HitSheetGrabber(),
                const SizedBox(height: 14),
                Text(
                  '设置第一教学周周一（开学日期）',
                  style: AppTextStyle.title3
                      .of(sheetContext, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  '格式：YYYY-MM-DD，自动归一到所在周的周一',
                  style: AppTextStyle.caption1
                      .of(sheetContext)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                HitTextField(controller: controller, hintText: '如 2026-08-31'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        final now = DateTime.now();
                        final monday = now.subtract(Duration(days: now.weekday - 1));
                        controller.text =
                            '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
                      },
                      child: const Text('填入本周一'),
                    ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).maybePop(),
                      child: const Text('取消'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final parts = controller.text.trim().split('-');
                        if (parts.length == 3) {
                          final y = int.tryParse(parts[0]);
                          final m = int.tryParse(parts[1]);
                          final d = int.tryParse(parts[2]);
                          if (y != null && m != null && d != null &&
                              y >= 2000 && y <= 2100 && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
                            Navigator.of(sheetContext).pop(DateTime(y, m, d));
                            return;
                          }
                        }
                        showHitToast(sheetContext, '日期格式应为 YYYY-MM-DD（如 2026-08-31）', level: BannerLevel.warning);
                      },
                      child: const Text('确定'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    disposeControllersAfterSheet([controller]);
    if (picked != null) {
      setState(() => _startTimeMs = GradTimeUtils.mondayMsOf(picked.millisecondsSinceEpoch));
    }
  }

  Future<void> _startImport() async {
    final term = _selectedTerm();
    final session = _session;
    if (_importing || term == null || session == null) return;
    setState(() {
      _importing = true;
      _errorMsg = '';
      _statusMsg = '正在从研究生课程系统拉取课表…';
    });
    try {
      final courses = await GradEasService.fetchTimetable(session, term);
      await AppStore.instance.saveSession(session);
      await _saveCoursesAndFinish(term, courses);
    } on GradEasError catch (e) {
      if (!mounted) return;
      if (e.kind == GradEasErrorKind.gcourseBridgeNeeded) {
        setState(() => _importing = false);
        await _openWebBridge(term, session);
        return;
      }
      if (e.kind == GradEasErrorKind.yjsglExpired) {
        setState(() {
          _needRelogin = true;
          _errorMsg = '研究生系统登录已过期，请点击下方按钮重新登录';
        });
      } else {
        setState(() => _errorMsg = e.message);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = '导入失败，可尝试网页通道直接同步：$e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _openWebBridge(GradTerm term, GradSession session) async {
    if (!mounted) return;
    setState(() {
      _statusMsg = '';
      _errorMsg = '';
    });
    final cancelled = await showHitConfirm(
      context,
      title: '网页通道同步课表',
      message: 'VPN 网关要求浏览器校验，将打开网页通道连接研究生课程系统并直接读取课表，是否继续？',
      confirmText: '继续',
    );
    if (!cancelled || !mounted) return;
    final rawBody = await pushHitPage<String>(
      context,
      EasWebBridgePage(
        mode: 'timetable',
        termCode: term.getCode(),
        studentId: session.studentId,
        isCurrentTerm: term.isCurrent,
      ),
    );
    if (rawBody == null || rawBody.isEmpty) {
      if (mounted) setState(() => _errorMsg = '网页通道未获取到课表数据，请重试或重新登录');
      return;
    }
    try {
      final courses = GradEasService.parseTimetableJson(rawBody);
      await _saveCoursesAndFinish(term, courses);
    } catch (e) {
      if (mounted) setState(() => _errorMsg = '网页通道课表解析失败：$e');
    }
  }

  Future<void> _saveCoursesAndFinish(GradTerm term, List<GradCourse> courses) async {
    if (courses.isEmpty) {
      if (mounted) {
        setState(() {
          _importing = false;
          _errorMsg = '该学期暂未查询到排课记录，请确认学期选择是否正确';
        });
      }
      return;
    }
    var maxWeek = GradTimeUtils.defaultTermTotalWeeks(term.getCode());
    for (final c in courses) {
      for (final w in c.weeks) {
        if (w > maxWeek) maxWeek = w;
      }
    }
    final tt = GradTimetable(
      name: term.name,
      termCode: term.getCode(),
      startTimeMs: GradTimeUtils.mondayMsOf(_startTimeMs),
      totalWeeks: maxWeek,
      courses: courses,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await AppStore.instance.upsertTimetable(
      tt,
      historyAction: '教务导入 ${term.name}',
    );
    if (!mounted) return;
    showHitToast(context, '成功导入 ${courses.length} 条研究生课程！', level: BannerLevel.success);
    Navigator.of(context).maybePop();
  }

  Future<void> _relogin() async {
    await pushHitPage<void>(context, const GradLoginPage());
    if (mounted) await _loadSessionAndTerms();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final term = _selectedTerm();
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '导入本部研究生课表',
        leading: hitBackButton(context),
      ),
      body: _loading
          ? Padding(
              padding: EdgeInsets.only(top: topInset + 80),
              child: Center(
                child: Text(
                  '正在读取研究生教务学期…',
                  style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
              children: [
                if (_needRelogin)
                  HitCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        GlyphIcon(AppGlyphs.warning, size: 30, color: colorScheme.error),
                        const SizedBox(height: 8),
                        Text(
                          _errorMsg.isNotEmpty ? _errorMsg : '尚未登录本部研究生教务系统',
                          textAlign: TextAlign.center,
                          style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.error),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _relogin,
                          child: const Text('重新登录教务'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (_statusMsg.isNotEmpty)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: ShapeDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.10),
                        shape: AppShape.all(12),
                      ),
                      child: Text(
                        _statusMsg,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.primary, height: 1.45),
                      ),
                    ),
                  if (_errorMsg.isNotEmpty)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: ShapeDecoration(
                        color: colorScheme.error.withValues(alpha: 0.10),
                        shape: AppShape.all(12),
                      ),
                      child: Text(
                        _errorMsg,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.error, height: 1.45),
                      ),
                    ),
                  HitCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '选择导入学期',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: _pickTerm,
                          behavior: HitTestBehavior.opaque,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      term?.name ?? '未选择',
                                      style: AppTextStyle.subheadline
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '学期代码：${term?.getCode() ?? ''}',
                                      style: AppTextStyle.caption1
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              HitTag(label: '切换', color: colorScheme.primary),
                            ],
                          ),
                        ),
                        const HitDivider(indent: 0),
                        const SizedBox(height: 12),
                        Text(
                          '第一教学周周一（开学日期）',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: _pickStartDate,
                          behavior: HitTestBehavior.opaque,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  GradTimeUtils.formatDateYMD(_startTimeMs),
                                  style: AppTextStyle.subheadline
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.onSurface),
                                ),
                              ),
                              HitTag(label: '调整日期', color: colorScheme.primary),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _importing ? null : _startImport,
                            child: Text(_importing ? '正在同步研究生课表…' : '一键导入研究生课表'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: (!_importing && term != null)
                                    ? () async {
                                        final session = _session;
                                        if (session != null) {
                                          await _openWebBridge(term, session);
                                        }
                                      }
                                    : null,
                                child: const Text('网页通道同步'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _relogin,
                                child: const Text('重新登录'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  HitCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '哈工大校本部官方作息时间（12 节）',
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '下午 13:45 / 晚间 18:30',
                          style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.primary),
                        ),
                        const SizedBox(height: 10),
                        for (final p in officialPeriods)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 46,
                                  child: Text(
                                    '第 ${p.index} 节',
                                    style: AppTextStyle.caption1.of(context).copyWith(
                                          color: (p.index == 5 || p.index == 9)
                                              ? colorScheme.primary
                                              : colorScheme.onSurfaceVariant,
                                          fontWeight: (p.index == 5 || p.index == 9)
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                  ),
                                ),
                                Text(
                                  '${p.startLabel()} - ${p.endLabel()}',
                                  style: AppTextStyle.caption1.of(context).copyWith(
                                        color: colorScheme.onSurface,
                                      ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
