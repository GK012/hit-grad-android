import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import 'campus_page.dart';
import 'profile_page.dart';
import 'tasks_page.dart';
import 'today_page.dart';
import 'timetable_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final pages = <Widget>[
      TodayPage(onOpenTab: _select),
      const TimetablePage(),
      const CampusPage(),
      const TasksPage(),
      const ProfilePage(),
    ];

    return Surface(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(index: _index, children: pages),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: NavigationDock(
              selectedIndex: _index,
              onSelected: _select,
              destinations: const [
                NavigationDockDestination(
                  glyph: AppGlyphs.dashboard,
                  label: '今日',
                ),
                NavigationDockDestination(glyph: AppGlyphs.clock, label: '课表'),
                NavigationDockDestination(
                  glyph: AppGlyphs.proxies,
                  label: '校内',
                ),
                NavigationDockDestination(
                  glyph: AppGlyphs.target,
                  label: '待办',
                ),
                NavigationDockDestination(
                  glyph: AppGlyphs.profiles,
                  label: '我的',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
