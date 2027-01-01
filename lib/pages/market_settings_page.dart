import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/market_models.dart';
import '../icons/app_glyphs.dart';
import '../services/market_service.dart';
import '../services/storage.dart';
import '../widgets/common.dart';

class MarketSettingsPage extends StatefulWidget {
  const MarketSettingsPage({super.key});

  @override
  State<MarketSettingsPage> createState() => _MarketSettingsPageState();
}

class _MarketSettingsPageState extends State<MarketSettingsPage> {
  late List<String> _enabledSourceIds;
  final _sourceFilterController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _modelController = TextEditingController();
  final _promptHintController = TextEditingController();
  final _keywordsController = TextEditingController();
  final _customRssController = TextEditingController();

  String _sourceFilterText = '';
  bool _hideRoutineNotices = true;
  bool _enableAiSearch = true;
  bool _jobMasterOnly = true;
  final Set<String> _expandedGroups = {'core', 'grad'};
  bool _testingAi = false;
  bool _showAdvanced = false;
  String _statusTip = '';

  @override
  void initState() {
    super.initState();
    final cfg = AppStore.instance.marketConfig;
    _enabledSourceIds = [...cfg.enabledSourceIds];
    _hideRoutineNotices = cfg.hideRoutineNotices;
    _enableAiSearch = cfg.enableAiSearch;
    _jobMasterOnly = cfg.jobMasterOnly;
    _baseUrlController.text = cfg.baseUrl;
    _apiKeyController.text = cfg.apiKey;
    _modelController.text = cfg.model;
    _promptHintController.text = cfg.customPromptHint;
    _keywordsController.text = cfg.watchKeywords.join(', ');
    _customRssController.text = cfg.customRssUrls.join('\n');
  }

  @override
  void dispose() {
    _sourceFilterController.dispose();
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _promptHintController.dispose();
    _keywordsController.dispose();
    _customRssController.dispose();
    super.dispose();
  }

  bool _isSourceOn(String id) => _enabledSourceIds.contains(id);

  void _toggleSource(String id) {
    setState(() {
      if (_enabledSourceIds.contains(id)) {
        _enabledSourceIds = _enabledSourceIds.where((s) => s != id).toList();
      } else {
        _enabledSourceIds = [..._enabledSourceIds, id];
      }
    });
  }

  bool _isGroupExpanded(String group) {
    if (_sourceFilterText.trim().isNotEmpty) return true;
    return _expandedGroups.contains(group);
  }

  void _toggleGroupExpanded(String group) {
    setState(() {
      if (_expandedGroups.contains(group)) {
        _expandedGroups.remove(group);
      } else {
        _expandedGroups.add(group);
      }
    });
  }

  List<PublicSourceDef> _sourcesByGroup(String group) {
    final kw = _sourceFilterText.trim().toLowerCase();
    return [
      for (final s in builtinPublicSources)
        if (s.group == group &&
            (kw.isEmpty || s.name.toLowerCase().contains(kw) || s.url.toLowerCase().contains(kw)))
          s,
    ];
  }

  int _enabledCountInGroup(String group) =>
      builtinPublicSources.where((s) => s.group == group && _isSourceOn(s.id)).length;

  int _totalCountInGroup(String group) => builtinPublicSources.where((s) => s.group == group).length;

  void _setGroupEnabled(String group, bool enabled) {
    final ids = getSourceIdsByGroup(group);
    final set = {..._enabledSourceIds};
    for (final id in ids) {
      if (enabled) {
        set.add(id);
      } else {
        set.remove(id);
      }
    }
    setState(() => _enabledSourceIds = set.toList());
  }

  void _applyPresetSources(String mode) {
    if (mode == 'default') {
      setState(() => _enabledSourceIds = getDefaultEnabledSourceIds());
      showHitToast(context, '已恢复推荐硕博默认（校级与研院核心源）', level: BannerLevel.success);
      return;
    }
    if (mode == 'core_grad') {
      setState(() => _enabledSourceIds = [...getSourceIdsByGroup('core'), ...getSourceIdsByGroup('grad')]);
      showHitToast(context, '已选中全部校级核心 + 研究生院硕博分栏', level: BannerLevel.success);
      return;
    }
    if (mode == 'all_colleges') {
      final set = {..._enabledSourceIds, ...getSourceIdsByGroup('college')};
      setState(() => _enabledSourceIds = set.toList());
      showHitToast(context, '已开启全部学部与学院官网', level: BannerLevel.success);
      return;
    }
    if (mode == 'all_hit') {
      setState(() => _enabledSourceIds = [for (final s in builtinPublicSources) s.id]);
      showHitToast(context, '已全选全部 ${builtinPublicSources.length} 个哈工大官方网站', level: BannerLevel.success);
    }
  }

  List<String> _parseCustomUrls(String raw) => [
        for (final seg in raw.split(RegExp(r'[\n,;，；]+')))
          if (seg.trim().startsWith('http://') || seg.trim().startsWith('https://')) seg.trim(),
      ];

  MarketAiConfig _buildConfig() {
    final old = AppStore.instance.marketConfig;
    return MarketAiConfig(
      baseUrl: _baseUrlController.text.trim().isNotEmpty
          ? _baseUrlController.text.trim()
          : 'https://api.deepseek.com/v1',
      apiKey: _apiKeyController.text.trim(),
      model: _modelController.text.trim().isNotEmpty ? _modelController.text.trim() : 'deepseek-chat',
      feedUrl: old.feedUrl,
      feedAuthHeader: old.feedAuthHeader,
      marketWebUrl: old.marketWebUrl,
      watchKeywords: MarketIntelService.parseKeywordsInput(_keywordsController.text),
      customPromptHint: _promptHintController.text.trim(),
      enabledSourceIds: _enabledSourceIds.isNotEmpty ? [..._enabledSourceIds] : getDefaultEnabledSourceIds(),
      customRssUrls: _parseCustomUrls(_customRssController.text),
      jobMajorKeywords: [...old.jobMajorKeywords],
      jobMasterOnly: _jobMasterOnly,
      hideRoutineNotices: _hideRoutineNotices,
      enableAiSearch: _enableAiSearch,
    );
  }

  Future<void> _saveConfig({bool silent = false}) async {
    final cfg = _buildConfig();
    await AppStore.instance.saveMarketConfig(cfg);
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _statusTip = '配置已保存（已启用 ${cfg.enabledSourceIds.length} 个官方源'
            '${cfg.hasAiReady() ? ' · AI 已就绪' : ' · 纯官方模式'}）';
      });
      showHitToast(context, '已保存设置', level: BannerLevel.success);
    }
  }

  Future<void> _testAi() async {
    if (_testingAi) return;
    setState(() {
      _testingAi = true;
      _statusTip = '正在测试 AI 接口连通性...';
    });
    try {
      final cfg = _buildConfig();
      final reply = await MarketIntelService.testAiConnection(cfg);
      await _saveConfig(silent: true);
      if (!mounted) return;
      setState(() {
        _statusTip = 'AI 接口连通成功（模型 ${cfg.model} 返回：${reply.substring(0, reply.length > 24 ? 24 : reply.length)}）';
      });
      showHitToast(context, 'AI 连通成功', level: BannerLevel.success);
    } catch (e) {
      final msg = e is MarketServiceError ? e.message : '测试失败';
      if (!mounted) return;
      setState(() => _statusTip = msg);
      showHitToast(context, msg, level: BannerLevel.error);
    } finally {
      if (mounted) setState(() => _testingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '官网筛选与 AI 设置',
        leading: hitBackButton(context),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saveConfig,
              child: const Text('保存'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          Text(
            '全部哈工大官网/学院自由勾选 · 无 Key 亦可纯官方运行',
            style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
          if (_statusTip.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: ShapeDecoration(
                color: colorScheme.primary.withValues(alpha: 0.10),
                shape: AppShape.all(12),
              ),
              child: Text(
                _statusTip,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: colorScheme.primary, height: 1.45),
              ),
            ),
          ],

          SectionHeader(
            title: '哈工大官方站点与全部学院筛选',
            subtitle: '已启用 ${_enabledSourceIds.length} / ${builtinPublicSources.length}',
          ),
          HitTextField(
            controller: _sourceFilterController,
            hintText: '搜索官网名称或域名，如：航天 / 研院 / 图书馆',
            onChanged: (v) => setState(() => _sourceFilterText = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ActionChip(label: '推荐默认', onTap: () => _applyPresetSources('default')),
              _ActionChip(label: '校级+研院', onTap: () => _applyPresetSources('core_grad')),
              _ActionChip(label: '全部32学院', onTap: () => _applyPresetSources('all_colleges')),
              _ActionChip(label: '全选${builtinPublicSources.length}站', onTap: () => _applyPresetSources('all_hit')),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '建议保持校级核心 + 研院硕博分栏，再勾选你所在学院或关注的研究院（开启 10~20 个速度最快，全选亦可分批并发抓取）。',
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
          ),
          const SizedBox(height: 10),
          for (final grp in sourceGroups) ...[
            _buildGroupBlock(context, grp),
            const SizedBox(height: 10),
          ],

          const SizedBox(height: 4),
          HitCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            radius: 18,
            child: Column(
              children: [
                _SwitchRow(
                  label: '默认折叠例行低优先通知',
                  subtitle: '自动折叠各学院心理辅导站预约表、消费帮扶、例行工会评选等，随时可一键展开',
                  value: _hideRoutineNotices,
                  onChanged: (v) => setState(() => _hideRoutineNotices = v),
                ),
                const HitDivider(),
                _SwitchRow(
                  label: '检索时自动运行 AI 原文精准总结（BYOK）',
                  subtitle: '填写下方 Base URL / API Key / Model 后生效；关闭时仍可在检索结果页手动触发 AI 归纳',
                  value: _enableAiSearch,
                  onChanged: (v) => setState(() => _enableAiSearch = v),
                ),
              ],
            ),
          ),

          const SectionHeader(
            title: 'AI 原文精读配置（BYOK · 可选）',
            subtitle: '密钥与模型仅保存在本机，不上传任何开发者服务器',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final preset in marketAiPresets)
                _ActionChip(
                  label: preset.name,
                  onTap: () {
                    setState(() {
                      _baseUrlController.text = preset.baseUrl;
                      _modelController.text = preset.model;
                      _statusTip = '${preset.name}：${preset.hint}';
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          HitTextField(controller: _modelController, hintText: 'Model ID（可自由修改）'),
          const SizedBox(height: 8),
          HitTextField(
            controller: _apiKeyController,
            hintText: 'API Key（仅保存在设备本地，不上传任何开发者服务器）',
            obscureText: true,
          ),
          const SizedBox(height: 8),
          HitTextField(controller: _baseUrlController, hintText: 'Base URL（OpenAI 兼容接口地址）'),
          const SizedBox(height: 8),
          HitTextField(
            controller: _promptHintController,
            hintText: 'AI 提炼偏好提示（如关注硕博、封楼、答辩等）',
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _testingAi ? null : _testAi,
                  child: Text(_testingAi ? '测试中…' : '测试 AI 连通性'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _saveConfig,
                  child: const Text('保存配置'),
                ),
              ),
            ],
          ),

          const SectionHeader(title: '就业与高级设置'),
          HitCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            radius: 18,
            child: Column(
              children: [
                _SwitchRow(
                  label: '就业查询默认优先硕博岗位',
                  subtitle: '直连 job.hit.edu.cn，可在「就业查询」页随时输入单位或关键词检索',
                  value: _jobMasterOnly,
                  onChanged: (v) => setState(() => _jobMasterOnly = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          HitTextField(
            controller: _keywordsController,
            hintText: '关键词高亮雷达（逗号分隔，如：封楼,答辩,奖学金）',
          ),
          const SizedBox(height: 8),
          HitTextField(
            controller: _customRssController,
            hintText: '额外自定义校内网页或 RSS 链接（每行一条）',
            maxLines: 3,
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => setState(() => _showAdvanced = !_showAdvanced),
            child: Text(
              _showAdvanced ? '收起高级说明 ▲' : '高级说明 ▼',
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.primary),
            ),
          ),
          if (_showAdvanced) ...[
            const SizedBox(height: 8),
            Text(
              '• 纯官方模式无需 API Key：跨站检索 today.hit.edu.cn 并自动读取候选官方正文重排。\n'
              '• 配置 Key 后：可在顶部「AI 查原文」、通知详情「AI 原文划重点」与「AI 硕博要事简报」中使用。\n'
              '• 自定义 RSS/网页链接会与内置 ${builtinPublicSources.length} 个官方源一并抓取。',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupBlock(BuildContext context, SourceGroupMeta grp) {
    final colorScheme = context.colorScheme;
    final expanded = _isGroupExpanded(grp.code);
    final enabled = _enabledCountInGroup(grp.code);
    final total = _totalCountInGroup(grp.code);
    final sources = _sourcesByGroup(grp.code);
    return HitCard(
      padding: const EdgeInsets.all(0),
      radius: 18,
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _toggleGroupExpanded(grp.code),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          grp.label,
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          grp.desc,
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$enabled/$total',
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.primary),
                  ),
                  const SizedBox(width: 4),
                  GlyphIcon(expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown, size: 18),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => _setGroupEnabled(grp.code, true),
                    child: const Text('全选本组'),
                  ),
                  TextButton(
                    onPressed: () => _setGroupEnabled(grp.code, false),
                    child: const Text('清空本组'),
                  ),
                ],
              ),
            ),
            const HitDivider(),
            if (sources.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '当前搜索词在该分组下无匹配项',
                  style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              )
            else
              for (final s in sources)
                PressSurface(
                  fill: const Color(0x00000000),
                  shape: AppShape.all(12),
                  onPressed: () => _toggleSource(s.id),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    children: [
                      IgnorePointer(
                        child: Checkbox(
                          value: _isSourceOn(s.id),
                          onChanged: (_) {},
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.name,
                              style: AppTextStyle.footnote
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                            Text(
                              s.url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.caption2
                                  .of(context)
                                  .copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: ShapeDecoration(
          color: colorScheme.primary.withValues(alpha: 0.12),
          shape: AppShape.all(999),
        ),
        child: Text(
          label,
          style: AppTextStyle.caption1
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.primary),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
