import 'dart:convert';

import 'package:flutter/services.dart';

class ContactEntry {
  ContactEntry({
    required this.id,
    required this.unit,
    required this.person,
    required this.role,
    required this.duties,
    required this.phones,
    required this.email,
    required this.officeLocation,
    required this.keywords,
    required this.pinyin,
    required this.initials,
  });

  final String id;
  final String unit;
  final String person;
  final String role;
  final String duties;
  final List<String> phones;
  final String email;
  final String officeLocation;
  final List<String> keywords;
  final String pinyin;
  final String initials;

  String get displayHeading =>
      [unit, person, role].where((s) => s.isNotEmpty).join(' · ');
}

class ContactHotline {
  ContactHotline({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.phone,
    required this.badge,
    required this.officeLocation,
    required this.sourceUrl,
  });

  final String id;
  final String title;
  final String subtitle;
  final String phone;
  final String badge;
  final String officeLocation;
  final String sourceUrl;
}

class ContactDepartment {
  ContactDepartment({
    required this.id,
    required this.name,
    required this.shortName,
    required this.category,
    required this.summary,
    required this.officeLocation,
    required this.mainPhone,
    required this.email,
    required this.sourceUrl,
    required this.accessNote,
    required this.keywords,
    required this.pinyin,
    required this.initials,
    required this.entries,
  });

  final String id;
  final String name;
  final String shortName;
  final String category;
  final String summary;
  final String officeLocation;
  final String mainPhone;
  final String email;
  final String sourceUrl;
  final String accessNote;
  final List<String> keywords;
  final String pinyin;
  final String initials;
  final List<ContactEntry> entries;
}

class CampusContactDirectory {
  CampusContactDirectory({
    this.campusTitle = '哈尔滨工业大学（校本部）',
    this.switchboard = '0451-86412114',
    this.address = '黑龙江省哈尔滨市南岗区西大直街92号',
    this.updatedAt = '',
    this.quickScenarios = const [],
    this.emergencyHotlines = const [],
    this.departments = const [],
  });

  final String campusTitle;
  final String switchboard;
  final String address;
  final String updatedAt;
  final List<String> quickScenarios;
  final List<ContactHotline> emergencyHotlines;
  final List<ContactDepartment> departments;
}

class ContactSearchHit {
  ContactSearchHit({
    required this.department,
    this.entry,
    required this.score,
    required this.matchHint,
  });

  final ContactDepartment department;
  final ContactEntry? entry;
  final int score;
  final String matchHint;
}

const contactCategories = <(String, String)>[
  ('all', '全部部门'),
  ('academic', '研院与教务'),
  ('financeAssets', '财务与报销'),
  ('studentAffairs', '学工与就业'),
  ('itLibrary', '网信与图书'),
  ('logisticsSecurity', '后勤与医疗'),
  ('administration', '综合行政'),
  ('faculties', '学院与学部'),
];

const _gradPriorityScenarios = <String>[
  '研究生院',
  '报销',
  '成绩单',
  '档案证明',
  '师生服务中心',
  '校园网',
  '后勤报修',
  '校医院急诊',
  '图书馆',
  '国际交流',
  '心理咨询',
  '报警求助',
];

class HitContactsService {
  static CampusContactDirectory? _cached;

  static Future<CampusContactDirectory> loadDirectory() async {
    if (_cached != null && _cached!.departments.isNotEmpty) {
      return _cached!;
    }
    try {
      final raw = await rootBundle.loadString('assets/campus_contacts_harbin.json');
      final dir = parseDirectoryJson(raw);
      if (dir.departments.isNotEmpty) {
        _cached = dir;
      }
      return dir;
    } catch (_) {
      return CampusContactDirectory();
    }
  }

  static CampusContactDirectory parseDirectoryJson(String rawJson) {
    try {
      final root = jsonDecode(rawJson) as Map<String, dynamic>;
      final hotlines = <ContactHotline>[];
      final rawHot = root['emergencyHotlines'];
      if (rawHot is List) {
        for (var i = 0; i < rawHot.length; i++) {
          final m = rawHot[i] as Map<String, dynamic>;
          final title = (m['title'] ?? '').toString().trim();
          if (title.isEmpty) continue;
          hotlines.add(ContactHotline(
            id: (m['id'] ?? 'hot_$i').toString(),
            title: title,
            subtitle: (m['subtitle'] ?? '').toString().trim(),
            phone: (m['phone'] ?? '').toString().trim(),
            badge: (m['badge'] ?? '').toString().trim(),
            officeLocation: (m['officeLocation'] ?? '').toString().trim(),
            sourceUrl: (m['sourceURL'] ?? '').toString().trim(),
          ));
        }
      }

      final depts = <ContactDepartment>[];
      final rawDepts = root['departments'];
      if (rawDepts is List) {
        for (var i = 0; i < rawDepts.length; i++) {
          final m = rawDepts[i] as Map<String, dynamic>;
          final name = (m['name'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          final entries = <ContactEntry>[];
          final rawEntries = m['entries'];
          if (rawEntries is List) {
            for (var j = 0; j < rawEntries.length; j++) {
              final em = rawEntries[j] as Map<String, dynamic>;
              entries.add(ContactEntry(
                id: (em['id'] ?? 'e_${i}_$j').toString(),
                unit: (em['unit'] ?? '').toString().trim(),
                person: (em['person'] ?? '').toString().trim(),
                role: (em['role'] ?? '').toString().trim(),
                duties: (em['duties'] ?? '').toString().trim(),
                phones: _strList(em['phones']),
                email: (em['email'] ?? '').toString().trim(),
                officeLocation: (em['officeLocation'] ?? '').toString().trim(),
                keywords: _strList(em['keywords']),
                pinyin: (em['pinyin'] ?? '').toString().toLowerCase(),
                initials: (em['initials'] ?? '').toString().toLowerCase(),
              ));
            }
          }
          depts.add(ContactDepartment(
            id: (m['id'] ?? 'dept_$i').toString(),
            name: name,
            shortName: (m['shortName'] ?? name).toString().trim(),
            category: (m['category'] ?? 'administration').toString().trim(),
            summary: (m['summary'] ?? '').toString().trim(),
            officeLocation: (m['officeLocation'] ?? '').toString().trim(),
            mainPhone: (m['mainPhone'] ?? '').toString().trim(),
            email: (m['email'] ?? '').toString().trim(),
            sourceUrl: (m['sourceURL'] ?? '').toString().trim(),
            accessNote: (m['accessNote'] ?? '').toString().trim(),
            keywords: _strList(m['keywords']),
            pinyin: (m['pinyin'] ?? '').toString().toLowerCase(),
            initials: (m['initials'] ?? '').toString().toLowerCase(),
            entries: entries,
          ));
        }
      }

      depts.sort((a, b) => _deptPriority(a).compareTo(_deptPriority(b)));
      return CampusContactDirectory(
        campusTitle: (root['campusTitle'] ?? '哈尔滨工业大学（校本部）').toString(),
        switchboard: (root['switchboard'] ?? '0451-86412114').toString(),
        address: (root['address'] ?? '黑龙江省哈尔滨市南岗区西大直街92号').toString(),
        updatedAt: (root['updatedAt'] ?? '').toString(),
        quickScenarios: _gradPriorityScenarios,
        emergencyHotlines: hotlines,
        departments: depts,
      );
    } catch (_) {
      return CampusContactDirectory();
    }
  }

  static int _deptPriority(ContactDepartment d) {
    if (d.name.contains('研究生院')) return 0;
    if (d.name.contains('计划财务处')) return 1;
    if (d.name.contains('师生服务中心')) return 2;
    if (d.name.contains('网络') || d.name.contains('图书馆')) return 3;
    if (d.name.contains('学生工作') || d.name.contains('心理')) return 4;
    if (d.name.contains('国际合作') || d.name.contains('档案')) return 5;
    if (d.category == 'faculties') return 7;
    return 6;
  }

  static List<String> _strList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static String sanitizeDialNumber(String raw) =>
      raw.replaceAll(RegExp(r'[^\d+]'), '');

  static List<ContactSearchHit> search(
    CampusContactDirectory dir,
    String rawQuery, {
    String category = 'all',
  }) {
    final q = rawQuery.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return const [];

    final hits = <ContactSearchHit>[];
    for (final dept in dir.departments) {
      if (category != 'all' && dept.category != category) continue;
      final dScore = _scoreDept(dept, tokens, digits);
      if (dScore > 0) {
        hits.add(ContactSearchHit(
          department: dept,
          score: dScore,
          matchHint: dept.summary.isNotEmpty ? dept.summary : dept.officeLocation,
        ));
      }
      for (final entry in dept.entries) {
        final eScore = _scoreEntry(dept, entry, tokens, digits);
        if (eScore > 0) {
          final hint = [entry.unit, entry.role, entry.duties]
              .where((s) => s.isNotEmpty)
              .join(' · ');
          hits.add(ContactSearchHit(
            department: dept,
            entry: entry,
            score: eScore,
            matchHint: hint,
          ));
        }
      }
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(60).toList();
  }

  static int _scoreDept(ContactDepartment d, List<String> tokens, String digits) {
    final nameL = d.name.toLowerCase();
    final shortL = d.shortName.toLowerCase();
    final sumL = d.summary.toLowerCase();
    final locL = d.officeLocation.toLowerCase();
    final kwL = d.keywords.join(' ').toLowerCase();
    final phoneDigits = d.mainPhone.replaceAll(RegExp(r'\D'), '');
    var total = 0;
    for (final t in tokens) {
      var s = 0;
      if (nameL.contains(t) || shortL.contains(t)) s = s < 95 ? 95 : s;
      if (kwL.contains(t)) s = s < 88 ? 88 : s;
      if (sumL.contains(t)) s = s < 72 ? 72 : s;
      if (locL.contains(t)) s = s < 65 ? 65 : s;
      if (d.pinyin.contains(t) || d.initials.contains(t)) s = s < 70 ? 70 : s;
      if (digits.length >= 4 && phoneDigits.contains(digits)) s = 100;
      if (s == 0) return 0;
      total += s;
    }
    if (d.name.contains('研究生院')) total += 8;
    return total;
  }

  static int _scoreEntry(
    ContactDepartment d,
    ContactEntry e,
    List<String> tokens,
    String digits,
  ) {
    final personL = e.person.toLowerCase();
    final unitL = e.unit.toLowerCase();
    final roleL = e.role.toLowerCase();
    final dutiesL = e.duties.toLowerCase();
    final locL = e.officeLocation.toLowerCase();
    final kwL = e.keywords.join(' ').toLowerCase();
    final deptL = '${d.name} ${d.shortName} ${d.keywords.join(' ')}'.toLowerCase();
    final phoneDigits = e.phones.join(' ').replaceAll(RegExp(r'\D'), '');
    var total = 0;
    for (final t in tokens) {
      var s = 0;
      if (personL == t) {
        s = 110;
      } else if (personL.contains(t)) {
        s = s < 96 ? 96 : s;
      }
      if (unitL.contains(t) || roleL.contains(t)) s = s < 85 ? 85 : s;
      if (kwL.contains(t)) s = s < 84 ? 84 : s;
      if (dutiesL.contains(t)) s = s < 76 ? 76 : s;
      if (locL.contains(t)) s = s < 64 ? 64 : s;
      if (e.pinyin.contains(t) || e.initials.contains(t)) s = s < 75 ? 75 : s;
      if (digits.length >= 4 && phoneDigits.contains(digits)) s = 105;
      if (s == 0 && deptL.contains(t)) s = 30;
      if (s == 0) return 0;
      total += s;
    }
    return total;
  }
}
