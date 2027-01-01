import 'dart:convert';

import '../data/json_helpers.dart';

const benbuPortalHome = 'https://i.hit.edu.cn/portal/home/';
const benbuCardUrl = 'https://i.hit.edu.cn/portal/card/detail';
const benbuOfficialRechargeHallUrl = 'https://xyk.hit.edu.cn/cassyno/index';

const int _dayMs = 86400000;
const int _shanghaiOffsetMs = 8 * 3600000;
const int cardLedgerPageSize = 20;

bool isBenbuHome(String url) =>
    RegExp(r'^https://i\.hit\.edu\.cn(?::443)?/portal(?:/home)?/?(?:[?#].*)?$').hasMatch(url);

bool isBenbuCardPage(String url) =>
    RegExp(r'^https://i\.hit\.edu\.cn(?::443)?/portal/card/detail/?(?:[?#].*)?$').hasMatch(url);

bool isAllowedBenbuPopupUrl(String url) =>
    RegExp(r'^https://(?:ids|i)\.hit\.edu\.cn(?::443)?/', caseSensitive: false).hasMatch(url);

class CardBalance {
  CardBalance({
    this.amount = '0.00',
    this.status = '',
    this.updatedAt = 0,
  });

  String amount;
  String status;
  int updatedAt;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'status': status,
        'updatedAt': updatedAt,
      };

  factory CardBalance.fromJson(Map<String, dynamic> m) => CardBalance(
        amount: asString(m['amount'], '0.00'),
        status: asString(m['status']),
        updatedAt: asInt(m['updatedAt']),
      );
}

class CardBillRow {
  CardBillRow({
    this.effectdate = '',
    this.tranamt = 0,
    this.tranname = '',
    this.mercname = '',
  });

  String effectdate;
  int tranamt; // negative cents
  String tranname;
  String mercname;

  Map<String, dynamic> toJson() => {
        'effectdate': effectdate,
        'tranamt': tranamt,
        'tranname': tranname,
        'mercname': mercname,
      };

  factory CardBillRow.fromJson(Map<String, dynamic> m) => CardBillRow(
        effectdate: asString(m['effectdate']),
        tranamt: asInt(m['tranamt']),
        tranname: asString(m['tranname']),
        mercname: asString(m['mercname']),
      );
}

class CardTransaction {
  CardTransaction({
    this.id = '',
    this.time = 0,
    this.cents = 0,
    this.merchant = '',
    this.type = '',
  });

  String id;
  int time;
  int cents; // negative cents
  String merchant;
  String type;

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time,
        'cents': cents,
        'merchant': merchant,
        'type': type,
      };

  factory CardTransaction.fromJson(Map<String, dynamic> m) => CardTransaction(
        id: asString(m['id']),
        time: asInt(m['time']),
        cents: asInt(m['cents']),
        merchant: asString(m['merchant']),
        type: asString(m['type']),
      );
}

class BenbuSpendingSummary {
  BenbuSpendingSummary({
    this.count = 0,
    this.skipped = 0,
    this.total = '0.00',
    this.today = '0.00',
    this.yesterday = '0.00',
    this.week = '0.00',
    this.month = '0.00',
    List<int>? daily,
    List<CardBillRow>? rows,
  })  : daily = daily ?? List<int>.filled(7, 0),
        rows = rows ?? <CardBillRow>[];

  int count;
  int skipped;
  String total;
  String today;
  String yesterday;
  String week;
  String month;
  List<int> daily;
  List<CardBillRow> rows;

  Map<String, dynamic> toJson() => {
        'count': count,
        'skipped': skipped,
        'total': total,
        'today': today,
        'yesterday': yesterday,
        'week': week,
        'month': month,
        'daily': daily,
        'rows': rows.map((e) => e.toJson()).toList(),
      };

  factory BenbuSpendingSummary.fromJson(Map<String, dynamic> m) => BenbuSpendingSummary(
        count: asInt(m['count']),
        skipped: asInt(m['skipped']),
        total: asString(m['total'], '0.00'),
        today: asString(m['today'], '0.00'),
        yesterday: asString(m['yesterday'], '0.00'),
        week: asString(m['week'], '0.00'),
        month: asString(m['month'], '0.00'),
        daily: () {
          final list = m['daily'] is List
              ? (m['daily'] as List).map((e) => asInt(e)).toList()
              : <int>[];
          while (list.length < 7) {
            list.add(0);
          }
          return list.length > 7 ? list.sublist(0, 7) : list;
        }(),
        rows: m['rows'] is List
            ? (m['rows'] as List).map((e) => CardBillRow.fromJson(asMap(e))).toList()
            : <CardBillRow>[],
      );
}

class CardSnapshot {
  CardSnapshot({
    this.studentId = '',
    CardBalance? balance,
    this.spending,
    List<CardTransaction>? transactions,
    this.updatedAt = 0,
  })  : balance = balance ?? CardBalance(),
        transactions = transactions ?? <CardTransaction>[];

  String studentId;
  CardBalance balance;
  BenbuSpendingSummary? spending;
  List<CardTransaction> transactions;
  int updatedAt;

  Map<String, dynamic> toJson() => {
        'studentId': studentId,
        'balance': balance.toJson(),
        'spending': spending?.toJson(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt,
      };

  factory CardSnapshot.fromJson(Map<String, dynamic> m) => CardSnapshot(
        studentId: asString(m['studentId']),
        balance: m['balance'] is Map ? CardBalance.fromJson(asMap(m['balance'])) : CardBalance(),
        spending: m['spending'] is Map ? BenbuSpendingSummary.fromJson(asMap(m['spending'])) : null,
        transactions: m['transactions'] is List
            ? (m['transactions'] as List).map((e) => CardTransaction.fromJson(asMap(e))).toList()
            : <CardTransaction>[],
        updatedAt: asInt(m['updatedAt']),
      );
}

enum CardHistoryRange { month, year, all }

class CardHistoryView {
  CardHistoryView({
    required this.range,
    required this.year,
    required this.month,
    required this.years,
    required this.page,
    required this.pages,
    required this.count,
    required this.amount,
    required this.rows,
  });

  final CardHistoryRange range;
  final int year;
  final int month;
  final List<int> years;
  final int page;
  final int pages;
  final int count;
  final String amount;
  final List<CardTransaction> rows;
}

class BenbuCardService {
  static const String balanceScript = r'''
(() => {
  try {
    if (location.origin !== 'https://i.hit.edu.cn') return '';
    if (location.pathname !== '/portal/card/detail' && location.pathname !== '/portal/card/detail/') return '';
    const titles = Array.from(document.querySelectorAll('[class*="statistic-title"]'));
    const balTitle = titles.find(el => (el.innerText || '').trim() === '卡内余额' && el.getClientRects().length > 0);
    if (!balTitle) return '';
    const cardBody = balTitle.closest('[class*="card-body"]');
    if (!cardBody || cardBody.querySelector('[class*="skeleton"]')) return '';
    const valEl = balTitle.nextElementSibling;
    const amountText = valEl ? (valEl.innerText || '').trim() : '';
    if (!amountText) return '';
    const idLabel = Array.from(cardBody.querySelectorAll('span')).find(s => (s.innerText || '').trim() === '编号');
    const idText = (idLabel && idLabel.parentElement && idLabel.parentElement.nextElementSibling)
      ? (idLabel.parentElement.nextElementSibling.innerText || '').trim()
      : '';
    return JSON.stringify([idText, amountText]);
  } catch (e) {
    return '';
  }
})()
''';

  static String spendingStartScript(int revision, {bool includeRows = true}) => '''
(() => {
  const KEY = Symbol.for('hitgrad.benbu.spending');
  const prev = window[KEY];
  if (prev && prev.ctrl) { try { prev.ctrl.abort(); } catch (_) {} }
  const ctrl = new AbortController();
  const state = { rev: $revision, done: false, result: '', error: '', ctrl };
  window[KEY] = state;

  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const timer = setTimeout(() => {
    if (!state.done) { state.done = true; state.error = 'timeout'; try { ctrl.abort(); } catch (_) {} }
  }, 27000);

  (async () => {
    try {
      if (location.origin !== 'https://i.hit.edu.cn' ||
          (location.pathname !== '/portal/card/detail' && location.pathname !== '/portal/card/detail/')) {
        state.error = 'route'; state.done = true; return;
      }
      const SH = 8 * 3600000;
      const nowSh = new Date(Date.now() + SH);
      const pad = (n) => String(n).padStart(2, '0');
      const ymdOf = (ms) => {
        const d = new Date(ms + SH);
        return '' + d.getUTCFullYear() + pad(d.getUTCMonth() + 1) + pad(d.getUTCDate());
      };
      const days = [];
      for (let i = 6; i >= 0; i--) days.push(ymdOf(Date.now() - i * 86400000));
      const todayYmd = days[6];
      const todayYm = todayYmd.slice(0, 6);
      const dow = (nowSh.getUTCDay() + 6) % 7;
      const monday = ymdOf(Date.now() - dow * 86400000);

      const transCount = () => performance.getEntriesByType('resource')
        .filter(e => String(e.name || '').includes('/portal_api/ykt/query_trans')).length;

      const waitTrans = async (before) => {
        for (let i = 0; i < 40; i++) {
          if (ctrl.signal.aborted) return;
          if (transCount() > before) { await sleep(180); return; }
          await sleep(120);
        }
      };

      const findRadio = (txt) => Array.from(document.querySelectorAll('label'))
        .find(l => (l.innerText || '').trim() === txt);

      let monthRadio = null;
      for (let i = 0; i < 20; i++) {
        monthRadio = findRadio('近一个月');
        if (monthRadio) break;
        await sleep(200);
      }
      if (!monthRadio) { state.error = 'portal'; state.done = true; return; }

      const isChecked = (lbl) => {
        const inp = lbl.querySelector('input');
        return (inp && inp.checked) || /checked/i.test(lbl.className || '');
      };
      if (isChecked(monthRadio)) {
        const wkRadio = findRadio('近一周');
        if (wkRadio) {
          const b1 = transCount();
          wkRadio.click();
          await waitTrans(b1);
        }
      }
      const b2 = transCount();
      monthRadio.click();
      await waitTrans(b2);

      const skipRe = /充值|补贴|退款|退费|撤销|冲正|冲销|转账|圈存|存款|返还/;
      const spendNameRe = /消费|扣款|支付|餐费|扣费|购餐|购物/;
      const merchColRe = /^(商户名称|商户名|消费地点|交易地点|商户|交易商户)\$/;
      const ledger = [];
      let count = 0, total = 0, today = 0, skipped = 0, week = 0, month = 0;
      const daily = [0, 0, 0, 0, 0, 0, 0];

      const parseDay = (raw) => {
        const s = String(raw || '').trim();
        if (/^\\d{10}\$/.test(s)) return ymdOf(Number(s) * 1000);
        if (/^\\d{13}\$/.test(s)) return ymdOf(Number(s));
        const m = s.match(/(\\d{4})[-/.年](\\d{1,2})[-/.月](\\d{1,2})/);
        if (!m) return '';
        return m[1] + pad(Number(m[2])) + pad(Number(m[3]));
      };

      let expected = -1;
      for (let page = 0; page < 25; page++) {
        if (ctrl.signal.aborted) return;
        const tables = Array.from(document.querySelectorAll('table'));
        const tbl = tables.find(t => (t.querySelector('thead')?.innerText || '').includes('消费金额'));
        if (!tbl) break;
        const ths = Array.from(tbl.querySelectorAll('thead th')).map(x => (x.innerText || '').trim());
        const iName = ths.findIndex(x => x.includes('交易名称'));
        const iTime = ths.findIndex(x => x.includes('交易时间'));
        const iAmt = ths.findIndex(x => x.includes('消费金额'));
        const iMerch = ths.findIndex(x => merchColRe.test(x));
        if (iTime < 0 || iAmt < 0) { state.error = 'rows'; state.done = true; return; }

        if (expected < 0) {
          const totEl = document.querySelector('[class*="pagination-total-text"]');
          const tm = (totEl?.innerText || '').match(/(\\d+)/);
          if (tm) expected = Number(tm[1]);
          if (expected > 500) { state.error = 'limit'; state.done = true; return; }
        }

        const trs = Array.from(tbl.querySelectorAll('tbody tr'));
        for (const tr of trs) {
          const tds = Array.from(tr.querySelectorAll('td')).map(x => (x.innerText || '').trim());
          if (tds.length <= Math.max(iTime, iAmt)) continue;
          const name = iName >= 0 ? (tds[iName] || '') : '';
          const timeStr = tds[iTime] || '';
          const amtStr = (tds[iAmt] || '').replace(/[￥¥元\\s,]/g, '').replace(/^−/, '-');
          const merch = iMerch >= 0 ? (tds[iMerch] || '').slice(0, 80) : '';
          if (skipRe.test(name)) continue;
          if (!/^-?\\d+(?:\\.\\d{1,2})?\$/.test(amtStr)) { skipped++; continue; }
          const val = Number(amtStr);
          if (!Number.isFinite(val) || val === 0) continue;
          if (!spendNameRe.test(name) && val > 0) { skipped++; continue; }
          const day = parseDay(timeStr);
          if (!day) { skipped++; continue; }
          if (day > todayYmd) continue;
          const absCents = Math.round(Math.abs(val) * 100);
          if (${includeRows ? 'true' : 'false'}) {
            ledger.push({ effectdate: timeStr, tranamt: -absCents, tranname: name.slice(0, 64), mercname: merch });
          }
          if (day.slice(0, 6) === todayYm) month += absCents;
          const di = days.indexOf(day);
          if (di >= 0) {
            daily[di] += absCents;
            count++;
            total += absCents;
            if (di === 6) today += absCents;
            if (day >= monday) week += absCents;
          }
        }

        const nextBtn = document.querySelector('li[class*="pagination-next"] button');
        if (!nextBtn || nextBtn.disabled || nextBtn.closest('li')?.className?.includes('disabled')) break;
        const bNext = transCount();
        nextBtn.click();
        await waitTrans(bNext);
      }

      const out = [count, total, today, skipped, week, month, ...daily];
      if (${includeRows ? 'true' : 'false'}) out.push(ledger);
      state.result = JSON.stringify(out);
      state.done = true;
    } catch (e) {
      state.error = 'network';
      state.done = true;
    } finally {
      clearTimeout(timer);
    }
  })();
  return 'started';
})()
''';

  static String spendingPollScript(int revision) => '''
(() => {
  const s = window[Symbol.for('hitgrad.benbu.spending')];
  if (!s || s.rev !== $revision) return 'missing';
  if (!s.done) return '';
  if (s.error) return 'err:' + s.error;
  return s.result || 'failed';
})()
''';

  static String normalizeReply(Object? raw) {
    if (raw == null) return '';
    var s = raw.toString().trim();
    if (s.isEmpty || s == 'null' || s == '""') return '';
    if (s == '"missing"') return 'missing';
    if (s == '"failed"') return 'failed';
    if (s.startsWith('"') && s.endsWith('"')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is String) return decoded;
      } catch (_) {}
    }
    return s;
  }

  static CardBalance parseBenbuCard(String raw, String studentId) {
    dynamic decoded = jsonDecode(raw);
    if (decoded is String) decoded = jsonDecode(decoded);
    if (decoded is! List || decoded.length < 2) {
      throw const FormatException('未能读取校园卡余额数据');
    }
    final id = decoded[0].toString().trim();
    final amountRaw = decoded[1].toString().trim();
    if (studentId.trim().isNotEmpty && id.isNotEmpty && id != studentId.trim()) {
      throw const FormatException('门户账号与当前教务学号不一致，请切换账号');
    }
    if (!RegExp(r'^[¥￥]?\s*-?(?:\d{1,9}|\d{1,3}(?:,\d{3}){1,2})(?:\.\d{1,2})?\s*元?$')
        .hasMatch(amountRaw)) {
      throw const FormatException('校园卡余额格式异常');
    }
    final cleaned = amountRaw.replaceAll(RegExp(r'[¥￥,\s元]'), '');
    final numVal = double.tryParse(cleaned);
    if (numVal == null) throw const FormatException('校园卡余额解析失败');
    return CardBalance(
      amount: numVal.toStringAsFixed(2),
      status: studentId.trim().isNotEmpty ? '本部校园卡' : '当前门户账号',
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static BenbuSpendingSummary parseBenbuSpending(String raw) {
    dynamic decoded = jsonDecode(raw);
    if (decoded is String) decoded = jsonDecode(decoded);
    if (decoded is! List || (decoded.length != 13 && decoded.length != 14)) {
      throw const FormatException('消费统计数据格式异常');
    }
    int asNonNegInt(dynamic v) {
      if (v is! num || v < 0 || v != v.truncateToDouble()) {
        throw const FormatException('消费统计数值无效');
      }
      return v.toInt();
    }

    final count = asNonNegInt(decoded[0]);
    final total = asNonNegInt(decoded[1]);
    final today = asNonNegInt(decoded[2]);
    final skipped = asNonNegInt(decoded[3]);
    final week = asNonNegInt(decoded[4]);
    final month = asNonNegInt(decoded[5]);
    final daily = [for (var i = 6; i < 13; i++) asNonNegInt(decoded[i])];
    final dailySum = daily.fold<int>(0, (a, b) => a + b);
    if (today > total ||
        count + skipped > 500 ||
        (count == 0) != (total == 0) ||
        daily[6] != today ||
        dailySum != total ||
        week > total) {
      throw const FormatException('消费统计校验未通过');
    }
    final rows = <CardBillRow>[];
    if (decoded.length == 14 && decoded[13] is List) {
      final rawRows = decoded[13] as List;
      if (rawRows.length > 500) throw const FormatException('流水条数超过上限');
      for (final r in rawRows) {
        if (r is! Map) continue;
        final amt = asInt(r['tranamt']);
        if (amt >= 0) continue;
        rows.add(CardBillRow(
          effectdate: asString(r['effectdate']),
          tranamt: amt,
          tranname: asString(r['tranname']),
          mercname: asString(r['mercname']),
        ));
      }
    }
    String fmt(int c) => (c / 100).toStringAsFixed(2);
    return BenbuSpendingSummary(
      count: count,
      skipped: skipped,
      total: fmt(total),
      today: fmt(today),
      yesterday: fmt(daily[5]),
      week: fmt(week),
      month: fmt(month),
      daily: daily,
      rows: rows,
    );
  }

  static String spendingErrorMessage(String raw) {
    final code = raw.startsWith('err:') ? raw.substring(4) : raw;
    if (code.startsWith('http-')) return '门户接口返回异常（$code），请稍后重试';
    switch (code) {
      case 'route':
        return '门户页面已跳转，请点击刷新重试';
      case 'portal':
        return '未找到近一个月消费筛选入口，请确认门户已完全加载';
      case 'limit':
        return '近一个月流水超过 500 笔，超出本地单次汇总上限';
      case 'rows':
      case 'records':
        return '门户流水表结构解析失败';
      case 'timeout':
        return '读取近一个月消费流水超时，请点击重试';
      case 'network':
        return '读取流水时网络异常，请检查连接后重试';
      default:
        return '暂时无法读取消费统计，请点击重试';
    }
  }

  static int parseBillTimestamp(String raw) {
    final s = raw.trim();
    if (RegExp(r'^\d{10}$').hasMatch(s)) return int.parse(s) * 1000;
    if (RegExp(r'^\d{13}$').hasMatch(s)) return int.parse(s);
    final m = RegExp(r'(\d{4})[-/.年](\d{1,2})[-/.月](\d{1,2})日?(?:[ T]?(\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?')
        .firstMatch(s);
    if (m == null) return 0;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final h = int.tryParse(m.group(4) ?? '0') ?? 0;
    final mi = int.tryParse(m.group(5) ?? '0') ?? 0;
    final sec = int.tryParse(m.group(6) ?? '0') ?? 0;
    return DateTime.utc(y, mo, d, h, mi, sec).millisecondsSinceEpoch - _shanghaiOffsetMs;
  }

  static List<CardTransaction> mergeCardTransactions(
    List<CardTransaction> existing,
    List<CardBillRow> incomingRows,
  ) {
    final byId = <String, CardTransaction>{
      for (final t in existing) t.id: t,
    };
    final sigCounter = <String, int>{};
    for (final row in incomingRows) {
      if (row.tranamt >= 0) continue;
      final ts = parseBillTimestamp(row.effectdate);
      if (ts <= 0) continue;
      final merchant = row.mercname.trim();
      final type = row.tranname.trim();
      final sig = '$ts|${row.tranamt}|$merchant|$type';
      final seq = sigCounter[sig] ?? 0;
      sigCounter[sig] = seq + 1;
      final id = '$sig:$seq';
      byId[id] = CardTransaction(
        id: id,
        time: ts,
        cents: row.tranamt,
        merchant: merchant,
        type: type,
      );
    }
    final list = byId.values.toList()
      ..sort((a, b) {
        final cmp = b.time.compareTo(a.time);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    return list;
  }

  static DateTime _shanghaiDate(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms + _shanghaiOffsetMs, isUtc: true);

  static String formatShanghaiTime(int ms) {
    if (ms <= 0) return '';
    final d = _shanghaiDate(ms);
    String p(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${p(d.month)}-${p(d.day)} ${p(d.hour)}:${p(d.minute)}';
  }

  static String dayLabelOffset(int index0to6, [int? nowMs]) {
    if (index0to6 == 6) return '今天';
    final ms = (nowMs ?? DateTime.now().millisecondsSinceEpoch) - (6 - index0to6) * _dayMs;
    final d = _shanghaiDate(ms);
    return '${d.month}/${d.day}';
  }

  static CardHistoryView buildCardHistoryView(
    List<CardTransaction> all, {
    required CardHistoryRange range,
    required int year,
    required int month,
    required int page,
  }) {
    final yearsSet = <int>{};
    for (final t in all) {
      yearsSet.add(_shanghaiDate(t.time).year);
    }
    final nowSh = _shanghaiDate(DateTime.now().millisecondsSinceEpoch);
    if (yearsSet.isEmpty) yearsSet.add(nowSh.year);
    final years = yearsSet.toList()..sort((a, b) => b.compareTo(a));
    final effYear = years.contains(year) ? year : years.first;
    final effMonth = month.clamp(1, 12);

    final filtered = all.where((t) {
      if (range == CardHistoryRange.all) return true;
      final d = _shanghaiDate(t.time);
      if (range == CardHistoryRange.year) return d.year == effYear;
      return d.year == effYear && d.month == effMonth;
    }).toList();

    final sumCents = filtered.fold<int>(0, (a, b) => a + b.cents.abs());
    final pages = filtered.isEmpty ? 1 : ((filtered.length + cardLedgerPageSize - 1) ~/ cardLedgerPageSize);
    final effPage = page.clamp(1, pages);
    final start = (effPage - 1) * cardLedgerPageSize;
    final slice = filtered.skip(start).take(cardLedgerPageSize).toList();

    return CardHistoryView(
      range: range,
      year: effYear,
      month: effMonth,
      years: years,
      page: effPage,
      pages: pages,
      count: filtered.length,
      amount: (sumCents / 100).toStringAsFixed(2),
      rows: slice,
    );
  }

  static CardSnapshot createDemoCardSnapshot([int? nowMs]) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final daily = [2450, 3100, 1850, 2700, 3400, 2250, 1650];
    final sum = daily.fold<int>(0, (a, b) => a + b);
    final weekSum = daily[4] + daily[5] + daily[6];
    const merchants = [
      '学苑楼一楼食堂',
      '学士楼二楼自选餐',
      '友来餐厅',
      '一校区超市',
      '学苑楼咖啡角',
      '正心楼自助打印',
    ];
    const centsList = [-1650, -1200, -1050, -1850, -1400, -850, -1550, -1100];
    final txs = <CardTransaction>[];
    for (var i = 0; i < centsList.length; i++) {
      final ts = now - (i * 12 + 2) * 3600000;
      txs.add(CardTransaction(
        id: 'demo_tx_$i',
        time: ts,
        cents: centsList[i],
        merchant: merchants[i % merchants.length],
        type: '刷卡消费',
      ));
    }
    String fmt(int c) => (c / 100).toStringAsFixed(2);
    return CardSnapshot(
      studentId: 'DEMO2026001',
      balance: CardBalance(amount: '186.50', status: '本地示例数据', updatedAt: now),
      spending: BenbuSpendingSummary(
        count: 14,
        skipped: 0,
        total: fmt(sum),
        today: fmt(daily[6]),
        yesterday: fmt(daily[5]),
        week: fmt(weekSum),
        month: fmt(sum + 18600),
        daily: daily,
      ),
      transactions: txs,
      updatedAt: now,
    );
  }
}
