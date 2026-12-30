import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../services/people_service.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class PeopleSearchPage extends StatefulWidget {
  const PeopleSearchPage({super.key});

  @override
  State<PeopleSearchPage> createState() => _PeopleSearchPageState();
}

class _PeopleSearchPageState extends State<PeopleSearchPage> {
  final _queryCtrl = TextEditingController();
  bool _searching = false;
  bool _loadingDetail = false;
  bool _loadingWebIntel = false;
  String _error = '';
  List<HitPersonBrief> _results = [];
  HitPersonDetail? _detail;
  HitPersonAiReport? _aiReport;
  HitWebIntelReport? _webReport;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _searching = true;
      _error = '';
      _detail = null;
      _aiReport = null;
      _webReport = null;
    });
    try {
      final list = await HitPeopleService.searchByName(q);
      if (mounted) {
        setState(() {
          _results = list;
          if (list.isEmpty) _error = '未在哈工大公开教师主页查到“$q”，请检查姓名或打开官网手查';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openPerson(HitPersonBrief brief) async {
    setState(() {
      _loadingDetail = true;
      _detail = null;
      _aiReport = null;
      _webReport = null;
    });
    try {
      final d = await HitPeopleService.fetchDetail(brief);
      final ai = await HitPeopleService.summarizePerson(d, AppStore.instance.marketConfig);
      if (mounted) {
        setState(() {
          _detail = d;
          _aiReport = ai;
        });
      }
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  Future<void> _runWebIntel() async {
    final d = _detail;
    if (d == null || _loadingWebIntel) return;
    setState(() => _loadingWebIntel = true);
    try {
      final rep = await HitPeopleService.fetchWebIntel(d, AppStore.instance.marketConfig);
      if (mounted) setState(() => _webReport = rep);
    } finally {
      if (mounted) setState(() => _loadingWebIntel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(context, title: '哈工大公开查人员', leading: hitBackButton(context)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          HitCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '仅检索哈工大官方公开教师主页与公开网页，不采集任何校内私密信息。',
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: HitTextField(
                        controller: _queryCtrl,
                        hintText: '输入教师/学者姓名（如：张...）',
                        onSubmitted: (_) => _search(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _searching ? null : _search,
                      child: Text(_searching ? '检索中' : '搜索'),
                    ),
                  ],
                ),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(_error, style: AppTextStyle.caption1.of(context).copyWith(color: hitAmber)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loadingDetail)
            const HitCard(padding: EdgeInsets.all(16), child: Text('正在抓取主页正文并生成 AI 摘要...')),

          if (_detail != null) ...[
            HitCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_detail!.name}  ${_detail!.title}',
                    style: AppTextStyle.title3.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _detail!.department,
                    style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  if (_detail!.email.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _detail!.email));
                        showHitToast(context, '已复制邮箱 ${_detail!.email}', level: BannerLevel.success);
                      },
                      child: Text(
                        '邮箱：${_detail!.email}（点击复制）',
                        style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.primary),
                      ),
                    ),
                  ],
                  if (_aiReport != null) ...[
                    const SizedBox(height: 10),
                    HitTag(
                      label: _aiReport!.aiGenerated ? 'AI 主页归纳 · ${_aiReport!.modelName}' : '公开字段速览',
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 6),
                    for (final f in _aiReport!.researchFocus)
                      Text('• $f', style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurface)),
                    if (_aiReport!.studentAdvice.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _aiReport!.studentAdvice,
                        style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _loadingWebIntel ? null : _runWebIntel,
                          child: Text(_loadingWebIntel ? '检索中...' : 'AI 检索背景/动态/风评'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => openInAppBrowser(context, '${_detail!.name} 官方主页', _detail!.homepageUrl),
                          child: const Text('打开官方主页'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (_webReport != null) ...[
            HitCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI 公开信息检索（背景 / 动态 / 评价）',
                    style: AppTextStyle.subheadline.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 8),
                  if (_webReport!.backgroundSummary.isNotEmpty)
                    Text('背景：${_webReport!.backgroundSummary}',
                        style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurface)),
                  if (_webReport!.reputationSummary.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('风评与讨论：${_webReport!.reputationSummary}',
                        style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant)),
                  ],
                  if (_webReport!.citations.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (var i = 0; i < _webReport!.citations.length; i++)
                      GestureDetector(
                        onTap: () => openInAppBrowser(
                            context, _webReport!.citations[i].title, _webReport!.citations[i].url),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '[${i + 1}] ${_webReport!.citations[i].title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.primary),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          for (final item in _results) ...[
            HitCard(
              padding: const EdgeInsets.all(14),
              child: GestureDetector(
                onTap: () => _openPerson(item),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.name}  ${item.title}',
                      style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.department.isEmpty ? '点击抓取详细公开主页' : item.department,
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
