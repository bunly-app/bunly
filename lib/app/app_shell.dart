import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/grammar/presentation/grammar_screen.dart';
import '../features/learning/presentation/notebook_screen.dart';
import '../features/learning/presentation/profile_screen.dart';
import '../features/learning/presentation/progress_screen.dart';
import '../features/learning/presentation/sync_banner.dart';
import '../features/learning/presentation/today_screen.dart';
import 'bunly_brand.dart';
import 'providers.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int selected = 0;
  final List<ScrollController> _tabControllers = List.generate(
    4,
    (_) => ScrollController(),
  );

  @override
  void dispose() {
    for (final controller in _tabControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == selected) {
      final controller = _tabControllers[index];
      if (controller.hasClients && controller.offset > 0) {
        if (MediaQuery.disableAnimationsOf(context)) {
          controller.jumpTo(0);
        } else {
          controller.animateTo(
            0,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        }
      }
      return;
    }
    setState(() => selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(configProvider).connected;
    final colors = Theme.of(context).colorScheme;

    return PopScope(
      canPop: selected == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && selected != 0) select(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const BunlyWordmark(),
          actionsPadding: const EdgeInsets.only(right: 10),
          actions: [
            IconButton(
              tooltip: 'Hồ sơ học tập',
              icon: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_outline,
                  size: 20,
                  color: colors.primary,
                ),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  if (connected) const SyncBanner(),
                  Expanded(
                    child: IndexedStack(
                      index: selected,
                      children: [
                        TodayScreen(
                          scrollController: _tabControllers[0],
                          onBrowse: () => select(1),
                        ),
                        GrammarScreen(scrollController: _tabControllers[1]),
                        NotebookScreen(
                          scrollController: _tabControllers[2],
                          onBrowse: () => select(1),
                        ),
                        ProgressScreen(scrollController: _tabControllers[3]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          key: const ValueKey('app-navigation'),
          selectedIndex: selected,
          onDestinationSelected: select,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'Hôm nay',
            ),
            NavigationDestination(icon: Icon(Icons.search), label: 'Tra cứu'),
            NavigationDestination(
              icon: Icon(Icons.auto_stories_outlined),
              selectedIcon: Icon(Icons.auto_stories),
              label: 'Sổ học',
            ),
            NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Tiến độ',
            ),
          ],
        ),
      ),
    );
  }
}
