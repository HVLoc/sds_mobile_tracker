import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'shell_controller.dart';

/// Main 4-tab Application Shell with [IndexedStack] and Material 3 [NavigationBar].
class ShellView extends GetView<ShellController> {
  const ShellView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Obx(
        () => IndexedStack(
          index: controller.currentIndex.value,
          children: <Widget>[
            _TabPlaceholder(
              title: 'Hôm nay',
              icon: Icons.today,
              subtitle:
                  '${controller.trackingItems.length} hạng mục đang theo dõi',
              isSeeding: controller.isSeeding.value,
            ),
            _TabPlaceholder(
              title: 'Quản lý',
              icon: Icons.list_alt,
              subtitle: '${controller.projects.length} dự án',
              isSeeding: controller.isSeeding.value,
            ),
            _TabPlaceholder(
              title: 'Tổng kết',
              icon: Icons.analytics,
              subtitle: 'Tổng kết tuân thủ theo tuần',
              isSeeding: controller.isSeeding.value,
            ),
            _TabPlaceholder(
              title: 'Cài đặt',
              icon: Icons.settings,
              subtitle: controller.currentUser.value?.email ?? 'Tài khoản',
              isSeeding: controller.isSeeding.value,
              onSignOut: controller.signOut,
            ),
          ],
        ),
      ),
      bottomNavigationBar: Obx(
        () => NavigationBar(
          selectedIndex: controller.currentIndex.value,
          onDestinationSelected: controller.changeTab,
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'Hôm nay',
            ),
            NavigationDestination(
              icon: Icon(Icons.list_alt_outlined),
              selectedIcon: Icon(Icons.list_alt),
              label: 'Quản lý',
            ),
            NavigationDestination(
              icon: Icon(Icons.analytics_outlined),
              selectedIcon: Icon(Icons.analytics),
              label: 'Tổng kết',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Cài đặt',
            ),
          ],
        ),
      ),
    );
  }
}

class _TabPlaceholder extends StatelessWidget {
  const _TabPlaceholder({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.isSeeding,
    this.onSignOut,
  });

  final String title;
  final IconData icon;
  final String subtitle;
  final bool isSeeding;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 12),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (isSeeding) ...<Widget>[
                const SizedBox(height: 16),
                const CircularProgressIndicator(),
              ],
              if (onSignOut != null) ...<Widget>[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
