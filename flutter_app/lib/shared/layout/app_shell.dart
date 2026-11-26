import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/user.dart';
import '../../features/admin/ai_status_pill.dart';
import '../../features/notifications/notification_widgets.dart';
import '../../features/notifications/notifications_controller.dart';
import '../widgets/brand.dart';
import '../widgets/ui.dart';

class NavItem {
  const NavItem(this.path, this.label, this.icon, this.roles, {required this.tab});

  final String path;
  final String label;
  final IconData icon;
  final Set<UserRole> roles;

  /// Shown in the phone tab bar (at most five per role). The rest stay reachable from the top bar.
  final bool tab;
}

/// Navigation only shows what a role may use; the backend enforces the same rules.
const navItems = <NavItem>[
  NavItem('/reports', 'My reports', LucideIcons.fileText, {UserRole.CITIZEN}, tab: true),
  NavItem('/reports/new', 'Report damage', LucideIcons.plus, {UserRole.CITIZEN}, tab: true),
  NavItem('/admin', 'Dashboard', LucideIcons.layoutDashboard, {UserRole.ADMIN}, tab: true),
  NavItem('/admin/reports', 'Reports', LucideIcons.fileText, {UserRole.ADMIN}, tab: true),
  NavItem('/admin/map', 'Map', LucideIcons.map, {UserRole.ADMIN}, tab: true),
  NavItem('/admin/analytics', 'Analytics', LucideIcons.chartNoAxesColumn, {UserRole.ADMIN}, tab: false),
  NavItem('/admin/engineers', 'Engineers', LucideIcons.users, {UserRole.ADMIN}, tab: true),
  NavItem('/engineer', 'My jobs', LucideIcons.briefcase, {UserRole.ENGINEER}, tab: true),
  NavItem('/engineer/history', 'History', LucideIcons.history, {UserRole.ENGINEER}, tab: true),
  NavItem('/chat', 'Messages', LucideIcons.messageSquare, {UserRole.ADMIN, UserRole.ENGINEER}, tab: true),
  NavItem('/profile', 'Profile', LucideIcons.userRound, {UserRole.CITIZEN, UserRole.ENGINEER}, tab: true),
  NavItem('/profile', 'Profile', LucideIcons.userRound, {UserRole.ADMIN}, tab: false),
];

/// The item for the current page: the one whose path is the longest prefix of the location, so
/// "/admin/reports/123" highlights Reports (not Dashboard).
String? activeNavPath(List<NavItem> items, String location) {
  final matches = items.map((i) => i.path).where((p) => location == p || location.startsWith('$p/')).toList()..sort((a, b) => b.length.compareTo(a.length));
  return matches.isEmpty ? null : matches.first;
}

/// Logged-in shell. Desktop (≥ 1024 px): fixed ink sidebar plus a light top bar with the AI status
/// (admins) and the notification bell. Phones and tablets: ink top bar plus a bottom tab bar within
/// thumb reach. One widget serves all three roles; only the items differ.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final items = navItems.where((i) => i.roles.contains(user.role)).toList();
    final active = activeNavPath(items, location);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.lg;
    final content = SafeArea(
      top: !wide,
      bottom: false,
      child: SingleChildScrollView(
        key: PageStorageKey('scroll:$location'),
        padding: EdgeInsets.fromLTRB(
          wide ? 32 : (MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 24 : 16),
          wide ? 32 : 24,
          wide ? 32 : (MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 24 : 16),
          wide ? 48 : 32,
        ),
        child: ContentWidth(child: child),
      ),
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _Sidebar(items: items, active: active, user: user),
            Expanded(
              child: Column(
                children: [
                  _DesktopTopBar(isAdmin: user.role == UserRole.ADMIN),
                  Expanded(child: content),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final tabs = items.where((i) => i.tab).toList();
    return Scaffold(
      appBar: _PhoneTopBar(user: user),
      body: content,
      bottomNavigationBar: _TabBar(tabs: tabs, active: active),
    );
  }
}

Future<void> _logout(BuildContext context, WidgetRef ref) async {
  await ref.read(authControllerProvider.notifier).logout();
  if (context.mounted) context.go('/login');
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.items, required this.active, required this.user});

  final List<NavItem> items;
  final String? active;
  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.civic;
    return Container(
      width: 240,
      color: c.chrome,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: InkWell(
              onTap: () => context.go('/'),
              child: const Align(alignment: Alignment.centerLeft, child: Brand(onDark: true)),
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            container: true,
            label: 'Main',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final item in items) _SidebarLink(item: item, current: item.path == active)],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.only(top: 16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Palette.ink700)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Avatar(name: user.fullName, dark: true),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.white),
                            ),
                            Text(roleLabel(user.role), style: const TextStyle(fontSize: 11, color: Palette.inkOnDark)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SidebarButton(icon: LucideIcons.logOut, label: 'Log out', onTap: () => _logout(context, ref)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarLink extends StatelessWidget {
  const _SidebarLink({required this.item, required this.current});

  final NavItem item;
  final bool current;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: current,
        link: true,
        child: Material(
          color: current ? Palette.ink800 : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.sm),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.go(item.path),
            hoverColor: Palette.ink800,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              decoration: current
                  ? const BoxDecoration(
                      border: Border(left: BorderSide(color: Palette.road400, width: 3)),
                    )
                  : null,
              padding: EdgeInsets.only(left: current ? 7 : 10, right: 10),
              child: Row(
                children: [
                  Icon(item.icon, size: 18, color: current ? Palette.white : Palette.inkOnDark),
                  const SizedBox(width: 10),
                  Text(
                    item.label,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: current ? Palette.white : Palette.inkOnDark),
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

class _SidebarButton extends StatelessWidget {
  const _SidebarButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(Radii.sm),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      hoverColor: Palette.ink800,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Palette.inkOnDark),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Palette.inkOnDark),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (isAdmin) ...[const AiStatusPill(), const SizedBox(width: 12)],
          const NotificationBellDropdown(),
        ],
      ),
    );
  }
}

class _PhoneTopBar extends ConsumerWidget implements PreferredSizeWidget {
  const _PhoneTopBar({required this.user});

  final User user;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.civic;
    final unread = ref.watch(unreadNotificationsProvider);
    return Material(
      color: c.chrome,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                InkWell(onTap: () => context.go('/'), child: const Brand(onDark: true, showTagline: false)),
                const Spacer(),
                _TopBarButton(
                  label: unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
                  onTap: () => context.go('/notifications'),
                  child: BellIcon(unread: unread, onDark: true),
                ),
                _TopBarButton(
                  label: 'Profile: ${user.fullName}',
                  onTap: () => context.go('/profile'),
                  child: Avatar(name: user.fullName, dark: true),
                ),
                _TopBarButton(
                  label: 'Log out',
                  onTap: () => _logout(context, ref),
                  child: const Icon(LucideIcons.logOut, size: 20, color: Palette.inkOnDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBarButton extends StatelessWidget {
  const _TopBarButton({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.sm),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Center(child: child)),
      ),
    ),
  );
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tabs, required this.active});

  final List<NavItem> tabs;
  final String? active;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Row(
            children: [
              for (final item in tabs)
                Expanded(
                  child: Semantics(
                    selected: item.path == active,
                    button: true,
                    label: item.label,
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Radii.sm),
                      onTap: () => context.go(item.path),
                      child: SizedBox(
                        height: 52,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(item.icon, size: 22, color: item.path == active ? c.accentText : c.textMuted),
                            const SizedBox(height: 2),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: item.path == active ? c.accentText : c.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
