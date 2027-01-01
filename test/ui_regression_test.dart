import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hit_grad_android/data/models.dart';
import 'package:hit_grad_android/main.dart';
import 'package:hit_grad_android/pages/about_page.dart';
import 'package:hit_grad_android/pages/campus_contacts_page.dart';
import 'package:hit_grad_android/pages/exam_task_page.dart';
import 'package:hit_grad_android/pages/grade_page.dart';
import 'package:hit_grad_android/pages/notice_portal_page.dart';
import 'package:hit_grad_android/pages/privacy_policy_page.dart';
import 'package:hit_grad_android/pages/rain_classroom_page.dart';
import 'package:hit_grad_android/pages/research_hub_page.dart';
import 'package:hit_grad_android/data/demo_data.dart';
import 'package:hit_grad_android/services/storage.dart';
import 'package:hit_grad_android/widgets/common.dart';

void main() {
  setUp(() {
    final store = AppStore.instance;
    store.initialized = true;
    store.privacyAccepted = true;
    store.session = GradSession(demoMode: true, studentName: '示例同学', studentId: 'DEMO');
    store.timetables = [];
    store.tasks = [GradTaskItem(title: '已完成任务', completed: true)];
    store.exams = [];
    store.appearance = GradAppearanceConfig(liquidGlass: false);
  });

  testWidgets('pushed pages inherit ViewScope and render hitAppBar without errors', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const HitGradApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // When all tasks are completed, TodayPage shows empty-state prompt instead of blank card.
    expect(find.textContaining('暂无未完成待办'), findsOneWidget);

    final navContext = tester.element(find.text('今日').first);

    // Push AboutPage and verify AppBar title renders cleanly (no ViewScope crash).
    pushHitPage<void>(navContext, const AboutPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('关于工大研助手'), findsOneWidget);

    // Pop back, then push ExamTaskPage and verify AppBar renders with actions.
    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const ExamTaskPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('待办与考试'), findsOneWidget);

    // Pop back, push PrivacyPolicyPage and NoticePortalPage (tab 1) to verify layout.
    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const PrivacyPolicyPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('隐私政策与用户协议'), findsOneWidget);

    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const NoticePortalPage(initialTab: 1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('通知与研究生常用入口'), findsOneWidget);

    // Pop back and smoke-test v1.5.0 pages: GradePage, CampusContactsPage, RainClassroomPage, ResearchHubPage.
    AppStore.instance.gradesCache = GradDemoData.createDemoGrades();
    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const GradePage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('成绩与绩点'), findsOneWidget);
    expect(find.text('分数段分布'), findsOneWidget);

    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const CampusContactsPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('校内办事查'), findsOneWidget);

    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const RainClassroomPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('长江雨课堂作业'), findsOneWidget);

    Navigator.of(navContext).pop();
    await tester.pumpAndSettle();
    pushHitPage<void>(navContext, const ResearchHubPage());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('硕博培养与科研台账'), findsOneWidget);
  });
}
