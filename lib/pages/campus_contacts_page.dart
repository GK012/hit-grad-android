import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/contacts_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class CampusContactsPage extends StatefulWidget {
  const CampusContactsPage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<CampusContactsPage> createState() => _CampusContactsPageState();
}

class _CampusContactsPageState extends State<CampusContactsPage> {
  final _searchCtrl = TextEditingController();
  CampusContactDirectory _directory = CampusContactDirectory();
  bool _loading = true;
  String _selectedCategory = 'all';
  String _expandedDeptId = '';
  List<ContactSearchHit> _hits = const [];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = widget.initialQuery;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final dir = await HitContactsService.loadDirectory();
    if (!mounted) return;
    setState(() {
      _directory = dir;
      _loading = false;
    });
    _refreshSearch();
  }

  void _refreshSearch() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      setState(() => _hits = const []);
      return;
    }
    setState(() {
      _hits = HitContactsService.search(_directory, q, category: _selectedCategory);
    });
  }

  Future<void> _dial(String rawPhone) async {
    final num = HitContactsService.sanitizeDialNumber(rawPhone);
    if (num.length < 3) {
      showHitToast(context, '未识别到有效电话号码', level: BannerLevel.warning);
      return;
    }
    HapticFeedback.selectionClick();
    final uri = Uri(scheme: 'tel', path: num);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        await Clipboard.setData(ClipboardData(text: rawPhone));
        if (mounted) showHitToast(context, '当前设备不支持拨号，已复制：$rawPhone');
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: rawPhone));
      if (mounted) showHitToast(context, '已复制号码：$rawPhone');
    }
  }

  Future<void> _copy(String text, String tip) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    if (mounted) showHitToast(context, tip, level: BannerLevel.success);
  }

  Future<void> _navigateOffice(String location) async {
    final b = HitCampusMap.matchBuilding(location);
    if (b == null) {
      await _copy(location, '已复制办公地点：$location');
      return;
    }
    HapticFeedback.selectionClick();
    final ok = await HitCampusMap.openNavigation(b, location);
    if (!ok && mounted) {
      await openInAppBrowser(context, '${b.name} · 位置导航', HitCampusMap.buildAmapWebUrl(b, location));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final bottomPad = MediaQuery.paddingOf(context).bottom + 36;
    final visibleDepts = _selectedCategory == 'all'
        ? _directory.departments
        : _directory.departments.where((d) => d.category == _selectedCategory).toList();

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '校内办事查',
        leading: hitBackButton(context),
        actions: [
          TextButton(
            onPressed: () => _dial(_directory.switchboard),
            child: const Text('总机'),
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: Text(
                '正在加载校内通讯录…',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, bottomPad),
              children: [
                // 搜索栏
                Row(
                  children: [
                    Expanded(
                      child: HitTextField(
                        controller: _searchCtrl,
                        hintText: '搜事项 / 部门 / 老师 / 拼音 / 电话（如：报销、研究生院）',
                        onChanged: (_) => _refreshSearch(),
                      ),
                    ),
                    if (_searchCtrl.text.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      OutlinedButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          _refreshSearch();
                        },
                        child: const Text('清空'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                // 分类筛选横条
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final cat in contactCategories) ...[
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedCategory = cat.$1);
                            _refreshSearch();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: ShapeDecoration(
                              color: _selectedCategory == cat.$1
                                  ? hitPrimaryFill(context)
                                  : SurfaceLevel.block.colorOf(colorScheme),
                              shape: AppShape.all(999),
                            ),
                            child: Text(
                              cat.$2,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: _selectedCategory == cat.$1)
                                  .copyWith(
                                    color: _selectedCategory == cat.$1
                                        ? const Color(0xFFFFFFFF)
                                        : colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (_searchCtrl.text.trim().isNotEmpty) ...[
                  Text(
                    '找到 ${_hits.length} 条匹配结果',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  if (_hits.isEmpty)
                    HitCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text(
                            '未找到相关办事窗口或联系方式',
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '可缩短关键词（如「报销」「成绩单」「出国」「医保」），或拨打总机 ${_directory.switchboard}',
                            textAlign: TextAlign.center,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final hit in _hits) ...[
                      _buildSearchHitCard(context, hit),
                      const SizedBox(height: 10),
                    ],
                ] else ...[
                  // 高频办事场景
                  HitCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '高频办事直达',
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final sc in _directory.quickScenarios)
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _searchCtrl.text = sc;
                                  _refreshSearch();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: hitPrimaryText(context).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    sc,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: hitPrimaryText(context)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 应急与服务热线
                  if (_selectedCategory == 'all' && _directory.emergencyHotlines.isNotEmpty) ...[
                    const SectionHeader(title: '校内应急与服务热线', subtitle: '点击直接拨号'),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final itemW = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final hot in _directory.emergencyHotlines)
                              SizedBox(
                                width: itemW,
                                child: HitCard(
                                  onPressed: () => _dial(hot.phone),
                                  padding: const EdgeInsets.all(12),
                                  radius: 16,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              hot.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyle.footnote
                                                  .of(context, emphasized: true)
                                                  .copyWith(color: colorScheme.onSurface),
                                            ),
                                          ),
                                          if (hot.badge.isNotEmpty)
                                            HitTag(
                                              label: hot.badge,
                                              color: (hot.badge == '急诊' || hot.badge == '24小时')
                                                  ? colorScheme.error
                                                  : hitPrimaryText(context),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        hot.phone,
                                        style: AppTextStyle.footnote
                                            .of(context, emphasized: true)
                                            .copyWith(color: hitPrimaryText(context)),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        hot.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.caption2
                                            .of(context)
                                            .copyWith(color: colorScheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 全部校内机构
                  SectionHeader(
                    title: '校内机构与办公窗口',
                    subtitle: '${visibleDepts.length} 个机构',
                  ),
                  const SizedBox(height: 8),
                  for (final dept in visibleDepts) ...[
                    _buildDepartmentCard(context, dept),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
    );
  }

  Widget _buildDepartmentCard(BuildContext context, ContactDepartment dept) {
    final colorScheme = context.colorScheme;
    final expanded = _expandedDeptId == dept.id;
    return HitCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _expandedDeptId = expanded ? '' : dept.id);
            },
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              dept.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.subheadline
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.onSurface),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${dept.entries.length} 项',
                            style: AppTextStyle.caption2
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      if (dept.summary.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          dept.summary,
                          maxLines: expanded ? 6 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                GlyphIcon(
                  expanded ? AppGlyphs.chevronDown : AppGlyphs.chevronForward,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (dept.mainPhone.isNotEmpty)
                _actionChip(
                  context,
                  '☎ ${dept.mainPhone}',
                  primary: true,
                  onTap: () => _dial(dept.mainPhone),
                ),
              if (dept.officeLocation.isNotEmpty)
                _actionChip(
                  context,
                  '📍 ${dept.officeLocation}',
                  onTap: () => _navigateOffice(dept.officeLocation),
                ),
              if (dept.sourceUrl.isNotEmpty)
                _actionChip(
                  context,
                  '官网',
                  onTap: () => openInAppBrowser(context, dept.shortName, dept.sourceUrl),
                ),
            ],
          ),
          if (expanded && dept.entries.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: SurfaceLevel.block.colorOf(colorScheme),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < dept.entries.length; i++) ...[
                    if (i > 0)
                      Container(height: 0.6, color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
                    _buildEntryRow(context, dept.entries[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEntryRow(BuildContext context, ContactEntry entry) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.displayHeading.isNotEmpty ? entry.displayHeading : entry.unit,
            style: AppTextStyle.footnote
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          if (entry.duties.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              entry.duties,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in entry.phones)
                _actionChip(context, '☎ $p', primary: true, onTap: () => _dial(p)),
              if (entry.email.isNotEmpty)
                _actionChip(
                  context,
                  '✉ ${entry.email}',
                  onTap: () => _copy(entry.email, '已复制邮箱：${entry.email}'),
                ),
              if (entry.officeLocation.isNotEmpty)
                _actionChip(
                  context,
                  '📍 ${entry.officeLocation}',
                  onTap: () => _navigateOffice(entry.officeLocation),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchHitCard(BuildContext context, ContactSearchHit hit) {
    final colorScheme = context.colorScheme;
    final entry = hit.entry;
    final title = entry != null
        ? (entry.displayHeading.isNotEmpty ? entry.displayHeading : hit.department.name)
        : hit.department.name;
    final phones = (entry != null && entry.phones.isNotEmpty)
        ? entry.phones
        : (hit.department.mainPhone.isNotEmpty ? [hit.department.mainPhone] : const <String>[]);
    final loc = (entry?.officeLocation.isNotEmpty == true)
        ? entry!.officeLocation
        : hit.department.officeLocation;
    final mail = (entry?.email.isNotEmpty == true) ? entry!.email : hit.department.email;

    return HitCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              HitTag(label: hit.department.shortName, color: hitPrimaryText(context)),
            ],
          ),
          if (hit.matchHint.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              hit.matchHint,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant, height: 1.45),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in phones)
                _actionChip(context, '☎ $p', filled: true, onTap: () => _dial(p)),
              if (loc.isNotEmpty)
                _actionChip(context, '📍 $loc', onTap: () => _navigateOffice(loc)),
              if (mail.isNotEmpty)
                _actionChip(context, '✉ 复制邮箱', onTap: () => _copy(mail, '已复制邮箱：$mail')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionChip(
    BuildContext context,
    String text, {
    bool primary = false,
    bool filled = false,
    required VoidCallback onTap,
  }) {
    final colorScheme = context.colorScheme;
    final bg = filled
        ? hitPrimaryFill(context)
        : (primary
            ? hitPrimaryText(context).withValues(alpha: 0.12)
            : SurfaceLevel.inset.colorOf(colorScheme));
    final fg = filled
        ? const Color(0xFFFFFFFF)
        : (primary ? hitPrimaryText(context) : colorScheme.onSurfaceVariant);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
        child: Text(
          text,
          style: AppTextStyle.caption1
              .of(context, emphasized: primary || filled)
              .copyWith(color: fg),
        ),
      ),
    );
  }
}
