import 'package:flutter/widgets.dart';

class PeriodTime {
  const PeriodTime(this.index, this.start, this.end);
  final int index;
  final String start;
  final String end;
}

/// 哈工大校本部官方作息时间（每节 50 分钟，小课间 5 分钟，大课间 15 分钟）。
const officialPeriods = <PeriodTime>[
  PeriodTime(1, '08:00', '08:50'),
  PeriodTime(2, '08:55', '09:45'),
  PeriodTime(3, '10:00', '10:50'),
  PeriodTime(4, '10:55', '11:45'),
  PeriodTime(5, '13:45', '14:35'),
  PeriodTime(6, '14:40', '15:30'),
  PeriodTime(7, '15:45', '16:35'),
  PeriodTime(8, '16:40', '17:30'),
  PeriodTime(9, '18:30', '19:20'),
  PeriodTime(10, '19:25', '20:15'),
  PeriodTime(11, '20:30', '21:20'),
  PeriodTime(12, '21:25', '22:15'),
];

String startOfPeriod(int period) => officialPeriods[period - 1].start;
String endOfPeriod(int period) => officialPeriods[period - 1].end;

int minutesOf(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.teacher,
    required this.room,
    required this.weekday,
    required this.startPeriod,
    required this.endPeriod,
    required this.credits,
    required this.color,
    this.weeks = '1-16周',
    this.note = '',
  });

  final String id;
  final String name;
  final String teacher;
  final String room;

  /// 1 = 周一 … 7 = 周日
  final int weekday;
  final int startPeriod;
  final int endPeriod;
  final double credits;
  final Color color;
  final String weeks;
  final String note;

  String get startTime => startOfPeriod(startPeriod);
  String get endTime => endOfPeriod(endPeriod);

  String get timeRange => '$startTime-$endTime';

  String get periodsText => startPeriod == endPeriod
      ? '第 $startPeriod 节'
      : '第 $startPeriod-$endPeriod 节';
}

class TodoItem {
  TodoItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.due,
    this.done = false,
    this.tag = '学习',
  });

  final String id;
  final String title;
  final String subtitle;
  final String due;
  bool done;
  final String tag;
}

class ExamItem {
  const ExamItem({
    required this.id,
    required this.name,
    required this.date,
    required this.time,
    required this.room,
    required this.seat,
    required this.daysLeft,
  });

  final String id;
  final String name;
  final String date;
  final String time;
  final String room;
  final String seat;
  final int daysLeft;
}

class CampusEntry {
  const CampusEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.detail,
  });

  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String detail;
}

class CampusNews {
  const CampusNews({
    required this.title,
    required this.date,
    required this.source,
    required this.body,
  });

  final String title;
  final String date;
  final String source;
  final String body;
}
