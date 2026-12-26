import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import 'info_settings_dialog.dart';
import 'notifications_sheet.dart';
import 'timer_view.dart';
import 'stats_view.dart';
import 'groups_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final st = context.read<AppState>();
      st.desktopShell.onNotificationClicked = () {
        if (!mounted) return;
        if (st.totalUnreadGroupMessages > 0 && st.unreadNotificationCount == 0) {
          setState(() => _tab = 2);
          if (!st.groupsLoading && st.groups.isEmpty) {
            st.loadGroups();
          }
        } else {
          showNotificationsAndBackgroundDialog(context);
        }
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final text = (String key) => AppText.text(st.languageCode, key);
    final user = st.user;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'CNT · ${user.nickname}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: text('notifications'),
            onPressed: () => showNotificationsAndBackgroundDialog(context),
            icon: _BadgedGroupIcon(
              icon: const Icon(Icons.notifications_outlined),
              showDot: st.unreadNotificationCount > 0,
            ),
          ),
          IconButton(
            tooltip: text('info_and_settings'),
            onPressed: () => showInfoAndSettingsDialog(context),
            icon: const Icon(Icons.info_outline),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(child: _CategoryPill(user.category)),
          ),
          IconButton(
            tooltip: text('logout'),
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AppState>().logout(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [TimerView(), StatsView(), GroupsView()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2 && !st.groupsLoading && st.groups.isEmpty) {
            st.loadGroups();
          }
        },
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer),
              label: text('timer')),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: text('stats')),
          NavigationDestination(
              icon: _BadgedGroupIcon(
                icon: const Icon(Icons.groups_outlined),
                showDot: st.totalUnreadGroupMessages > 0,
              ),
              selectedIcon: _BadgedGroupIcon(
                icon: const Icon(Icons.groups),
                showDot: st.totalUnreadGroupMessages > 0,
              ),
              label: text('groups')),
        ],
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String category;
  const _CategoryPill(this.category);

  @override
  Widget build(BuildContext context) {
    final label = category.isEmpty ? '—' : category;
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = (width * 0.45).clamp(160.0, 360.0);
    final scheme = Theme.of(context).colorScheme;
    // Container가 콘텐츠 너비에 맞춰 늘어나고, maxWidth 초과 시에만 말줄임.
    return Tooltip(
      message: label,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.55)),
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.32),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _BadgedGroupIcon extends StatelessWidget {
  final Widget icon;
  final bool showDot;
  const _BadgedGroupIcon({required this.icon, required this.showDot});

  @override
  Widget build(BuildContext context) {
    if (!showDot) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        Positioned(
          right: -3,
          top: -2,
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.redAccent,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}
