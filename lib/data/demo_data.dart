import 'market_models.dart';
import 'models.dart';

/// 仅用于无学号体验的纯本地合成示例数据。
class GradDemoData {
  static GradSession createDemoSession() => GradSession(
        demoMode: true,
        studentId: 'DEMO2026001',
        studentName: '示例研究生',
        loginTimeMs: DateTime.now().millisecondsSinceEpoch,
        gcourseSyncedAtMs: DateTime.now().millisecondsSinceEpoch,
      );

  static List<GradTerm> createDemoTerms() => [
        GradTerm.create('2026-2027', '1', '2026-2027学年 秋季学期（示例）', true),
      ];

  static GradTimetable createDemoTimetable() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final thisMonday = monday.millisecondsSinceEpoch;
    return GradTimetable(
      id: 'demo_tt_2026_1',
      name: '2026-2027学年 秋季学期（示例）',
      termCode: 'DEMO:2026-20271',
      startTimeMs: thisMonday - 14 * 24 * 60 * 60 * 1000,
      totalWeeks: 16,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      courses: createDemoCourses(),
    );
  }

  static List<GradCourse> createDemoCourses() {
    final allWeeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    final oddWeeks = [1, 3, 5, 7, 9, 11, 13, 15];
    final list = <GradCourse>[];

    void add(String name, String teacher, String room, String prop, int day,
        int begin, int count, List<int> weeks, int color) {
      list.add(GradCourse(
        name: name,
        teacher: teacher,
        classroom: room,
        courseProperty: prop,
        dayOfWeek: day,
        beginSection: begin,
        sectionCount: count,
        weeks: [...weeks],
        colorIndex: color,
      ));
    }

    add('矩阵分析', '张教授', '正心楼 212', '学位必修', 1, 1, 2, allWeeks, 0);
    add('高等结构动力学', '李教授', '格物楼 504', '学位必修', 1, 5, 2, allWeeks, 1);
    add('非线性振动', '王教授', '致知楼 301', '专业选修', 2, 3, 2, allWeeks, 2);
    add('有限元仿真与工程应用', '陈副教授', '科学园 2H-408', '专业选修', 3, 5, 2, allWeeks, 3);
    add('研究生学术英语写作', '刘老师', '正心楼 108', '公共必修', 4, 1, 2, allWeeks, 4);
    add('课题组学术研讨会', '导师组', '实验楼 B305', '科研环节', 5, 5, 2, allWeeks, 5);
    add('数值计算方法前沿', '赵教授', '格物楼 302', '选修课', 6, 3, 2, oddWeeks, 6);
    add('文献精读与论文写作研讨', '导师组', '图书馆研讨室 402', '科研环节', 7, 5, 2, allWeeks, 7);
    return list;
  }

  static GradGradeResult createDemoGrades() {
    final res = GradGradeResult()
      ..includesAllTerms = false
      ..fetchedAt = DateTime.now().millisecondsSinceEpoch;
    void add(String name, String term, double credit, String score, double num, String prop) {
      res.items.add(GradGradeItem()
        ..courseName = name
        ..termName = term
        ..credit = credit
        ..scoreText = score
        ..numericScore = num
        ..courseProperty = prop);
    }

    add('矩阵分析', '2026-2027学年秋季学期', 3, '93', 93, '学位必修');
    add('高等结构动力学', '2026-2027学年秋季学期', 3, '90', 90, '学位必修');
    add('非线性振动', '2026-2027学年秋季学期', 2, '88', 88, '专业选修');
    add('有限元仿真与工程应用', '2026-2027学年秋季学期', 2, '95', 95, '专业选修');
    add('自然辩证法概论', '2026-2027学年秋季学期', 1, '优秀', -1, '公共必修');
    return res;
  }

  static List<GradTaskItem> createDemoTasks() => [
        GradTaskItem(
          id: 'demo_task_1',
          title: '整理本周组会汇报 PPT 与仿真对比图',
          category: '组会',
          dueText: '本周五 13:45',
          note: '重点补充网格无关性验证结果',
        ),
        GradTaskItem(
          id: 'demo_task_2',
          title: '完成高等结构动力学第三章习题',
          category: '作业',
          dueText: '下周一上课前',
        ),
      ];

  static List<GradExamItem> createDemoExams() => [
        GradExamItem(
          id: 'demo_exam_1',
          courseName: '矩阵分析（期末考试）',
          dateText: '2027-01-08',
          timeText: '08:30-10:30',
          location: '正心楼 212',
          seat: 'A-18',
          timestampMs: DateTime.now().millisecondsSinceEpoch + 20 * 24 * 60 * 60 * 1000,
        ),
      ];

  static MarketFeedMeta createDemoMarketMeta() => MarketFeedMeta()
    ..digestSummary =
        '本地示例：正心楼考试期间临时封闭提醒、研究生院本学期学位答辩与开题节点、学业奖学金评定公告及学院学术报告通知（离线示例数据）。'
    ..updatedAt = DateTime.now().millisecondsSinceEpoch
    ..sourceLabel = '本地示例预览';

  static List<MarketIntelItem> createDemoMarketItems() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final list = <MarketIntelItem>[];

    void add(String id, String category, String sourceId, String sourceName,
        String sourceGroup, String title, String summary, List<String> highlights,
        List<String> tags, String publishedAt, int heatScore, int offset) {
      list.add(MarketIntelItem(
        id: id,
        category: category,
        sourceId: sourceId,
        sourceName: sourceName,
        sourceGroup: sourceGroup,
        title: title,
        summary: summary,
        highlights: highlights,
        tags: tags,
        publishedAt: publishedAt,
        heatScore: heatScore,
        isRoutine: category == 'routine',
        createdAt: now - offset * 60000,
      ));
    }

    add(
      'demo_notice_urgent_1',
      'urgent',
      'today_hit_notice',
      '今日哈工大 · 研究生院',
      'core',
      '关于研究生招生考试期间教学楼封闭管理的通知（示例）',
      '一校区正心楼及相连暖廊入口将在考试期间实行封闭管理，请提前带走教室内个人书本物品，其他教学楼正常开放。',
      ['🏢 正心楼及暖廊', '⏰ 周五 18:00—周日 20:00', '📌 需提前带走物品'],
      ['封楼通知', '考试安排'],
      '2026-12-14',
      95,
      1,
    );
    add(
      'demo_notice_grad_1',
      'grad',
      'hitgs_degree',
      '研院 · 毕业/答辩/学位',
      'grad',
      '关于开展本学期硕士、博士学位论文预答辩与送审工作的通知（示例）',
      '请拟申请本学期学位的硕士、博士研究生按规定时间在研究生管理系统提交论文盲审材料，逾期顺延至下一批次。',
      ['🎓 硕士 / 博士研究生', '⏰ 本月底前系统提交', '📄 需导师审核签字'],
      ['硕博答辩', '学位送审'],
      '2026-12-13',
      88,
      2,
    );
    add(
      'demo_notice_award_1',
      'award',
      'hitgs_award',
      '研院 · 奖助学金/三助',
      'grad',
      '关于申报本学年研究生创新学术论坛与助研津贴核对的通知（示例）',
      '参与交叉学科前沿学术论坛现场签到可计入研究生学术报告次数；请同步核对本月助研、助教岗位津贴发放信息。',
      ['🎁 计学术报告次数', '💰 助研津贴核对', '📍 活动中心 201'],
      ['奖助学金', '学术报告'],
      '2026-12-12',
      84,
      3,
    );
    add(
      'demo_notice_college_1',
      'college',
      'col_sa',
      '航天学院',
      'college',
      '航天学院关于组织研究生中期检查与学术交流会的通知（示例）',
      '面向二年级硕士及博士研究生，请按所在学科方向提交中期检查报告与汇报 PPT。',
      ['🏛 航天学院', '🎓 研二 / 博士生', '📅 下周三 13:45'],
      ['学院通知', '中期检查'],
      '2026-12-11',
      80,
      4,
    );
    return list;
  }
}
