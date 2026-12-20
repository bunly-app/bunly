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
    const columnWidth = 640.0;
    final safeWidth =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    final gutter = safeWidth > columnWidth
        ? (safeWidth - columnWidth) / 2
        : 0.0;
    final scaler = MediaQuery.textScalerOf(context);
    final stackedBrand = safeWidth < scaler.scale(120) + 136;

    return PopScope(
      canPop: selected == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && selected != 0) select(0);
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: stackedBrand ? scaler.scale(48) + 8 : kToolbarHeight,
          actionsPadding: EdgeInsets.only(right: gutter + 8),
          title: Padding(
            padding: EdgeInsets.only(left: gutter),
            child: Row(
              children: [
                const ExcludeSemantics(child: BunlyLogoMark()),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Bunly',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                          color: colors.primary,
                        ),
                      ),
                      Text(
                        'ぶんぽう',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Hồ sơ học tập',
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                backgroundColor: colors.surfaceContainerLowest,
                foregroundColor: colors.primary,
              ),
              icon: const Icon(Icons.person_outline),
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
              constraints: const BoxConstraints(maxWidth: columnWidth),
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
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: columnWidth),
              child: NavigationBar(
                backgroundColor: Colors.transparent,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                key: const ValueKey('app-navigation'),
                selectedIndex: selected,
                onDestinationSelected: select,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.today_outlined),
                    selectedIcon: Icon(Icons.today),
                    label: 'Hôm nay',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.search),
                    label: 'Tra cứu',
                  ),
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
          ),
        ),
      ),
    );
  }
}
