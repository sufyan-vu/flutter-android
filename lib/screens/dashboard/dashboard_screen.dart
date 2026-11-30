import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/change_password_screen.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../auth/login_screen.dart';
import '../maintenance/maintenance_list_screen.dart';
import '../maintenance/asset_scan_screen.dart';
import '../inventory/asset_create_screen.dart';
import '../maintenance/maintenance_create_screen.dart';
import '../analytics/analytics_screen.dart';
import '../notifications/notification_screen.dart';
import '../../services/notification_navigation_service.dart';

class DashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const DashboardScreen({super.key, required this.user});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool _loggingOut = false;
  int _unreadCount = 0;

  String get _name => widget.user['name']?.toString() ?? 'Hospital User';

  String get _designation =>
      widget.user['designation']?.toString() ?? 'Staff Member';

  String get _email => widget.user['email']?.toString() ?? '';

@override
void initState() {
  super.initState();

  NotificationNavigationService.setAuthenticated(true);

  _loadUnreadCount();
}

  Future<void> _loadUnreadCount() async {
    try {
      final result = await NotificationService.getNotifications();

      if (!mounted) return;

      setState(() {
        _unreadCount = result['unread_count'] as int? ?? 0;
      });
    } catch (e) {
      debugPrint('Could not load unread notification count: $e');
    }
  }

  Future<void> _handleBack() async {
    if (_selectedIndex != 0) {
      _selectPage(0);
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Exit application?'),
        content: const Text('Are you sure you want to exit?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );

    if (shouldExit == true) {
      SystemNavigator.pop();
    }
  }

  Future<void> _logout() async {
    if (_loggingOut) return;

    setState(() => _loggingOut = true);
    NotificationNavigationService.setAuthenticated(false);
    try {
      await AuthService.logout();
    } catch (_) {
      // Local token is deleted even if the server cannot be reached.
    }

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _selectPage(int index) {
    if (index < 0 || index > 4) return;

    final wasNotificationsPage = _selectedIndex == 3;

    setState(() => _selectedIndex = index);

    if (wasNotificationsPage && index != 3) {
      _loadUnreadCount();
    }

    Navigator.popUntil(context, (route) => route.isFirst);
  }

  void _showAppearanceSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ValueListenableBuilder<ThemeMode>(
            valueListenable: AppTheme.themeModeNotifier,
            builder: (context, selectedMode, child) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Appearance',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Choose how Hospital Operations looks on this device.',
                    ),
                    const SizedBox(height: 12),

                    RadioGroup<ThemeMode>(
                      groupValue: selectedMode,
                      onChanged: (value) {
                        if (value != null) {
                          AppTheme.setThemeMode(value);
                        }
                      },
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RadioListTile<ThemeMode>(
                            value: ThemeMode.system,
                            title: Text('System default'),
                            secondary: Icon(Icons.settings_suggest_outlined),
                          ),
                          RadioListTile<ThemeMode>(
                            value: ThemeMode.light,
                            title: Text('Light mode'),
                            secondary: Icon(Icons.light_mode_outlined),
                          ),
                          RadioListTile<ThemeMode>(
                            value: ThemeMode.dark,
                            title: Text('Dark mode'),
                            secondary: Icon(Icons.dark_mode_outlined),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _openNewComplaint() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MaintenanceCreateScreen()),
    );
  }

  Widget _notificationIcon({required double size, Color? color}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.notifications_rounded, size: size, color: color),
        if (_unreadCount > 0)
          Positioned(
            top: -7,
            right: -9,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                _unreadCount > 9 ? '9+' : '$_unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomNavigationItem({
    required int index,
    required IconData icon,
    required String tooltip,
  }) {
    final isSelected = _selectedIndex == index;

    Widget iconWidget = Icon(
      icon,
      size: isSelected ? 29 : 28,
      color: isSelected ? Colors.white : AppTheme.textSecondary,
    );

    if (index == 3) {
      iconWidget = _notificationIcon(
        size: isSelected ? 29 : 28,
        color: isSelected ? Colors.white : AppTheme.textSecondary,
      );
    }

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            onTap: () => _selectPage(index),
            borderRadius: BorderRadius.circular(30),
            child: SizedBox(
              height: 58,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: iconWidget),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.35),
              width: 0.7,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: Row(
          children: [
            _buildBottomNavigationItem(
              index: 0,
              icon: Icons.home_rounded,
              tooltip: 'Home',
            ),
            _buildBottomNavigationItem(
              index: 1,
              icon: Icons.build_rounded,
              tooltip: 'Maintenance',
            ),
            _buildBottomNavigationItem(
              index: 2,
              icon: Icons.qr_code_scanner_rounded,
              tooltip: 'Scan',
            ),
            _buildBottomNavigationItem(
              index: 3,
              icon: Icons.notifications_rounded,
              tooltip: 'Notifications',
            ),
            _buildBottomNavigationItem(
              index: 4,
              icon: Icons.person_rounded,
              tooltip: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildDashboard(),
      const MaintenanceListScreen(),
      const _ModulePlaceholder(title: 'Barcode Scanner'),
      const NotificationScreen(),
      _buildProfile(),
    ];

    final titles = [
      'Hospital Operations',
      'Maintenance',
      'Asset Scanner',
      'Notifications',
      'My Profile',
    ];

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titles[_selectedIndex]),
          actions: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => _selectPage(3),
              icon: _notificationIcon(size: 25),
            ),
          ],
        ),
        drawer: _buildDrawer(),
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: _buildBottomNavigationBar(),
      ),
    );
  }

  Widget _buildDrawer() {
    return NavigationDrawer(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        Navigator.pop(context);
        _selectPage(index);
      },
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: Text(
            'Hospital Operations',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        const Divider(),
        const NavigationDrawerDestination(
          icon: Icon(Icons.home_outlined),
          label: Text('Dashboard'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.build_outlined),
          label: Text('Maintenance'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.qr_code_scanner),
          label: Text('Asset Scanner'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.notifications_outlined),
          label: Text('Notifications'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.person_outline),
          label: Text('My Profile'),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(28, 22, 16, 8),
          child: Text(
            'ACCOUNT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: const Text('Logout'),
          onTap: () {
            Navigator.pop(context);
            _logout();
          },
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Quick Access'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _quickAction(
                  icon: Icons.add_circle_outline,
                  title: 'New Complaint',
                  onTap: _openNewComplaint,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _quickAction(
                  icon: Icons.qr_code_scanner,
                  title: 'Scan Asset',
                  onTap: () => _selectPage(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),
          _sectionTitle('Hospital Services'),
          const SizedBox(height: 15),
          _serviceTile(
            icon: Icons.build_outlined,
            title: 'Maintenance Management',
            onTap: () => _selectPage(1),
          ),
          const SizedBox(height: 15),
          _serviceTile(
            icon: Icons.inventory_2_outlined,
            title: 'Asset Management',
            onTap: _openAssetManagement,
          ),
          const SizedBox(height: 15),
          _serviceTile(
            icon: Icons.analytics_outlined,
            title: 'Reports and Analytics',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
              );
            },
          ),
          const SizedBox(height: 15),
          _serviceTile(
            icon: Icons.person_outline,
            title: 'My Profile',
            onTap: () => _selectPage(4),
          ),
        ],
      ),
    );
  }

  void _openChangePassword() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
    );
  }

  Widget _buildProfile() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Text(
            _name,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          Text(
            _designation,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 28),
          _profileField('Name', _name),
          _profileField('Email', _email),
          _profileField('Designation', _designation),
          _profileField(
            'Employee ID',
            widget.user['employee_id']?.toString() ?? 'Not available',
          ),
          _profileField(
            'Phone',
            widget.user['phone']?.toString() ?? 'Not available',
          ),

          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text(
                'Appearance',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('System, Light or Dark mode'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _showAppearanceSettings,
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _openChangePassword,
              icon: const Icon(Icons.lock_reset),
              label: const Text('Change Password'),
            ),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 25),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _loggingOut ? null : _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileField(String label, String value) {
    return Card(
      child: ListTile(
        title: Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: AppTheme.textPrimary,
      ),
    );
  }

  Widget _quickAction({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 27, color: AppTheme.primary),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _serviceTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppTheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  void _openAssetManagement() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Asset Management',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.add_box_outlined),
                  title: const Text('Register New Asset'),
                  subtitle: const Text(
                    'Register equipment and generate its barcode',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AssetCreateScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.qr_code_scanner),
                  title: const Text('Scan Asset Barcode'),
                  subtitle: const Text('Find an already registered asset'),
                  onTap: () async {
                    Navigator.pop(sheetContext);

                    final asset = await Navigator.push<Map<String, dynamic>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const AssetScanScreen(complaintMode: false),
                      ),
                    );

                    if (!mounted || asset == null) return;

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            MaintenanceCreateScreen(initialAsset: asset),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ModulePlaceholder extends StatelessWidget {
  final String title;

  const _ModulePlaceholder({required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FilledButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AssetScanScreen(complaintMode: false),
            ),
          );
        },
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan Asset Barcode'),
      ),
    );
  }
}
