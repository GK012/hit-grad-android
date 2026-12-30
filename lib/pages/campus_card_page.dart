import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/research_models.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'web_browser_page.dart';

class CampusCardPage extends StatefulWidget {
  const CampusCardPage({super.key});

  @override
  State<CampusCardPage> createState() => _CampusCardPageState();
}

class _CampusCardPageState extends State<CampusCardPage> {
  static const _officialHallUrl = 'https://xyk.hit.edu.cn/cassyno/index';

  Future<void> _addRecord({required bool isRecharge}) async {
    final titleCtrl = TextEditingController(text: isRecharge ? '校园卡官方充值' : '食堂消费');
    final amtCtrl = TextEditingController();
    final ok = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (ctx) => AlertDialog(
          title: isRecharge ? '记录一笔充值' : '记录一笔消费',
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('保存')),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HitTextField(controller: titleCtrl, hintText: '说明（如 一食堂 / 浴室 / 官方充值）'),
              const SizedBox(height: 10),
              HitTextField(controller: amtCtrl, hintText: '金额（元，如 18.5）'),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    final val = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (val <= 0) return;
    final now = DateTime.now();
    final date = '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final hub = AppStore.instance.researchHub;
    final signed = isRecharge ? val : -val;
    hub.cardBalanceYuan = (hub.cardBalanceYuan + signed).clamp(0, 99999);
    hub.cardRecords.insert(
      0,
      CampusCardRecord()
        ..id = generateId('card')
        ..title = titleCtrl.text.trim()
        ..dateText = date
        ..amountYuan = signed,
    );
    await AppStore.instance.saveResearchHub(hub);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return ListenableBuilder(
      listenable: AppStore.instance,
      builder: (context, _) {
        final hub = AppStore.instance.researchHub;
        return PrismScaffold(
          bar: hitAppBar(context, title: '哈工大校园卡', leading: hitBackButton(context)),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
            children: [
              HitCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '本机记账参考余额',
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '¥ ${hub.cardBalanceYuan.toStringAsFixed(2)}',
                      style: AppTextStyle.title1.of(context, emphasized: true).copyWith(color: colorScheme.primary),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => openInAppBrowser(context, '哈工大校园卡官方服务大厅', _officialHallUrl),
                            child: const Text('应用内打开官方大厅'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => launchUrl(Uri.parse(_officialHallUrl), mode: LaunchMode.externalApplication),
                            child: const Text('系统浏览器打开'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '说明：充值与挂失请通过哈工大校园卡官方服务大厅完成，本应用不经手任何资金或第三方支付通道。',
                      style: AppTextStyle.caption2.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => _addRecord(isRecharge: false), child: const Text('+ 记一笔消费'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () => _addRecord(isRecharge: true), child: const Text('+ 记一笔充值'))),
                ],
              ),
              const SizedBox(height: 12),
              HitCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '线下圈存与服务网点（本部）',
                      style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• 一校区：学苑楼一楼大厅、主楼一楼、各公寓楼自助圈存机\n'
                      '• 二校区：主楼一楼大厅、美食广场入口自助终端\n'
                      '• 校园卡服务中心电话：0451-86414659',
                      style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (hub.cardRecords.isNotEmpty)
                HitCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < hub.cardRecords.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hub.cardRecords[i].title,
                                      style: AppTextStyle.footnote
                                          .of(context, emphasized: true)
                                          .copyWith(color: colorScheme.onSurface),
                                    ),
                                    Text(
                                      hub.cardRecords[i].dateText,
                                      style: AppTextStyle.caption2
                                          .of(context)
                                          .copyWith(color: colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${hub.cardRecords[i].amountYuan >= 0 ? '+' : ''}¥${hub.cardRecords[i].amountYuan.toStringAsFixed(2)}',
                                style: AppTextStyle.footnote.of(context, emphasized: true).copyWith(
                                      color: hub.cardRecords[i].amountYuan >= 0 ? hitGreen : colorScheme.onSurface,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (i < hub.cardRecords.length - 1) const HitDivider(indent: 14),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
