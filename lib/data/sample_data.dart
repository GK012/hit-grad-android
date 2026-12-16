import 'package:flutter/widgets.dart';

import 'models.dart';

const hitBlue = Color(0xFF2F6BFF);
const hitTeal = Color(0xFF0F9E95);
const hitIndigo = Color(0xFF5B5BD6);
const hitAmber = Color(0xFFD97706);
const hitRose = Color(0xFFD6456B);
const hitGreen = Color(0xFF16A34A);
const hitCyan = Color(0xFF0891B2);
const hitViolet = Color(0xFF7C3AED);

const sampleCourses = <Course>[
  Course(
    id: 'c1',
    name: '现代振动理论',
    teacher: '张伟 教授',
    room: '正心楼 204',
    weekday: 1,
    startPeriod: 1,
    endPeriod: 2,
    credits: 3,
    color: hitBlue,
    note: '闭卷考试，可带计算器',
  ),
  Course(
    id: 'c2',
    name: '弹塑性力学',
    teacher: '李强 教授',
    room: '诚意楼 308',
    weekday: 1,
    startPeriod: 5,
    endPeriod: 6,
    credits: 3,
    color: hitIndigo,
    note: '第 8 周交大作业',
  ),
  Course(
    id: 'c3',
    name: '最优控制理论',
    teacher: '王磊 副教授',
    room: '主楼 412',
    weekday: 1,
    startPeriod: 9,
    endPeriod: 10,
    credits: 2,
    color: hitViolet,
    note: '每周课后习题',
  ),
  Course(
    id: 'c4',
    name: '有限元方法',
    teacher: '赵敏 教授',
    room: '明德楼 201',
    weekday: 2,
    startPeriod: 3,
    endPeriod: 4,
    credits: 3,
    color: hitTeal,
    note: '上机作业：自编程序',
  ),
  Course(
    id: 'c5',
    name: '结构动力学',
    teacher: '陈刚 教授',
    room: '正心楼 501',
    weekday: 3,
    startPeriod: 1,
    endPeriod: 2,
    credits: 3,
    color: hitCyan,
    note: '期中随堂测验',
  ),
  Course(
    id: 'c6',
    name: '随机振动',
    teacher: '刘洋 副教授',
    room: '诚意楼 205',
    weekday: 3,
    startPeriod: 5,
    endPeriod: 6,
    credits: 2,
    color: hitGreen,
    note: '读书报告 3000 字',
  ),
  Course(
    id: 'c7',
    name: '高等动力学',
    teacher: '周涛 教授',
    room: '正心楼 303',
    weekday: 4,
    startPeriod: 3,
    endPeriod: 4,
    credits: 3,
    color: hitAmber,
    note: '第 16 周结课',
  ),
  Course(
    id: 'c8',
    name: '线性系统理论',
    teacher: '孙鹏 副教授',
    room: '主楼 310',
    weekday: 5,
    startPeriod: 1,
    endPeriod: 2,
    credits: 3,
    color: hitRose,
    note: '每周一交作业',
  ),
  Course(
    id: 'c9',
    name: '非线性振动',
    teacher: '吴昊 教授',
    room: '诚意楼 402',
    weekday: 5,
    startPeriod: 5,
    endPeriod: 6,
    credits: 2,
    color: hitViolet,
    note: '专题汇报 10 分钟',
  ),
];

final sampleTodos = <TodoItem>[
  TodoItem(
    id: 't1',
    title: '提交有限元上机作业',
    subtitle: '明德楼 201 · 赵敏老师',
    due: '今天 23:59',
    tag: '作业',
  ),
  TodoItem(
    id: 't2',
    title: '复习矩阵论第二章',
    subtitle: '特征值与 Jordan 标准型',
    due: '明天 10:00',
    tag: '复习',
  ),
  TodoItem(
    id: 't3',
    title: '预约空教室做小组讨论',
    subtitle: '一行 4 人 · 约 2 小时',
    due: '本周五前',
    tag: '小组',
  ),
];

const sampleExams = <ExamItem>[
  ExamItem(
    id: 'e1',
    name: '现代振动理论与应用',
    date: '2026-12-24',
    time: '14:00-16:00',
    room: '诚意楼 308',
    seat: '18 号',
    daysLeft: 8,
  ),
  ExamItem(
    id: 'e2',
    name: '有限元方法',
    date: '2026-12-29',
    time: '09:00-11:00',
    room: '明德楼 201',
    seat: '07 号',
    daysLeft: 13,
  ),
  ExamItem(
    id: 'e3',
    name: '弹塑性力学',
    date: '2027-01-05',
    time: '14:00-16:00',
    room: '正心楼 204',
    seat: '22 号',
    daysLeft: 20,
  ),
];

const campusEntries = <CampusEntry>[
  CampusEntry(
    id: 's1',
    title: '空教室查询',
    subtitle: '按时间 / 教学楼筛选可用教室',
    category: '教室',
    detail: '今日第 5-6 节可用：诚意楼 205、正心楼 204、正心楼 303、明德楼 201、主楼 310。',
  ),
  CampusEntry(
    id: 's2',
    title: '校历与教学周',
    subtitle: '2026 秋季学期 · 第 16 周',
    category: '校历',
    detail: '第一教学周从 2026-08-31 开始，秋季学期共 17 个教学周，第 18 周为考试周。',
  ),
  CampusEntry(
    id: 's3',
    title: '校园地图',
    subtitle: '哈工大本部 · 诚意楼 / 正心楼 / 主楼',
    category: '地图',
    detail: '主楼位于校园中轴，正心楼在主楼东侧，诚意楼与明德楼相邻；步行 5 分钟内可达。',
  ),
  CampusEntry(
    id: 's4',
    title: '校车时刻',
    subtitle: '本部 ⇄ 二校区 · 工作日 15 分钟/班',
    category: '出行',
    detail: '工作日 07:00-21:00 每 15 分钟一班，周六日 30 分钟一班，可在西门或主楼前乘车。',
  ),
  CampusEntry(
    id: 's5',
    title: '图书馆座位',
    subtitle: '今日余位 126 · 2 号楼自习区',
    category: '学习',
    detail: '开放时间 07:30-22:00，可通过哈工大图书馆公众号提前预约 4 层与 5 层座位。',
  ),
  CampusEntry(
    id: 's6',
    title: '体育馆预约',
    subtitle: '游泳馆 / 羽毛球 / 健身房',
    category: '运动',
    detail: '羽毛球 18:00-20:00 还有 2 个场地，游泳馆单次 2 小时，刷校园卡入场。',
  ),
  CampusEntry(
    id: 's7',
    title: '天气预报',
    subtitle: '哈尔滨 · 今晚 -18℃ 有风',
    category: '天气',
    detail: '今日晴转多云，午后风力 3-4 级，体感温度 -22℃，出门注意保暖。',
  ),
  CampusEntry(
    id: 's8',
    title: '办事指南',
    subtitle: '在读证明 / 成绩单 / 补办校园卡',
    category: '服务',
    detail: '在读证明与成绩单可在网上办事大厅申请，自助打印点在主楼一楼大厅。',
  ),
];

const campusNews = <CampusNews>[
  CampusNews(
    title: '关于 2026 秋季学期研究生课程考核安排的通知',
    date: '2026-12-15',
    source: '研究生院',
    body: '本学期课程考核集中于第 18-19 教学周，请各位同学登录研究生管理系统核对考试时间与地点，按时参加。',
  ),
  CampusNews(
    title: '本部图书馆 2 号楼自习区延长开放时间',
    date: '2026-12-12',
    source: '图书馆',
    body: '即日起至期末考试结束，2 号楼自习区开放时间延长至 23:00，夜间自习请从东门进出。',
  ),
  CampusNews(
    title: '哈工大与航天科技集团签署联合培养协议',
    date: '2026-12-10',
    source: '新闻网',
    body: '双方将在航天力学、先进结构与控制方向开展研究生联合培养与科研合作。',
  ),
];

const todayWeather = (
  city: '哈尔滨',
  temp: '-12°',
  condition: '晴',
  high: '-8°',
  low: '-19°',
  wind: '西北风 3-4 级',
);
