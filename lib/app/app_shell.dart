import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/grammar/presentation/grammar_screen.dart';
import '../features/learning/presentation/notebook_screen.dart';
import '../features/learning/presentation/profile_screen.dart';
import '../features/learning/presentation/progress_screen.dart';
import '../features/learning/presentation/sync_banner.dart';
import '../features/settings/presentation/japanese_packs_ui.dart';

import 'bunly_brand.dart';
import 'providers.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int selected = 0;
  final searchFocus = FocusNode();
  void browse() {
    select(0);
    ref.read(grammarBrowseProvider.notifier).state = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || selected != 0) return;
      if (_tabControllers.first.hasClients) _tabControllers.first.jumpTo(0);
      searchFocus.requestFocus();
    });
  }

  final List<ScrollController> _tabControllers = List.generate(
    3,
    (_) => ScrollController(),
  );

  @override
  void dispose() {
    for (final controller in _tabControllers) {
      controller.dispose();
    }
    searchFocus.dispose();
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
    final syncLearning = ref.watch(configProvider).syncLearning;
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
                  color: colors.secondaryContainer,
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
                  if (syncLearning) const SyncBanner(),
                  const JapanesePacksBanner(),
                  Expanded(
                    child: IndexedStack(
                      index: selected,
                      children: [
                        GrammarScreen(
                          active: selected == 0,
                          scrollController: _tabControllers[0],
                          searchFocus: searchFocus,
                        ),
                        NotebookScreen(
                          scrollController: _tabControllers[1],
                          onBrowse: browse,
                        ),
                        ProgressScreen(scrollController: _tabControllers[2]),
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
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Học',
            ),

            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks_rounded),
              label: 'Sổ học',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Tiến độ',
            ),
          ],
        ),
      ),
    );
  }
}
