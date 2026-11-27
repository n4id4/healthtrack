import 'doctor_notification_badge.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../screens/doctor/doctor_notifications_screen.dart';
import 'language_switcher.dart';

class DoctorNavBar extends StatelessWidget implements PreferredSizeWidget {
  final String currentPage;

  static const double _navBarHeight = 70.0;
  static const double _horizontalPadding = 24.0;
  static const double _verticalPadding = 12.0;
  static const double _navItemSpacing = 32.0;
  static const double _compactBreakpoint = 900.0;

  const DoctorNavBar({Key? key, required this.currentPage}) : super(key: key);

  @override
  Size get preferredSize => const Size.fromHeight(_navBarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < _compactBreakpoint;

            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _horizontalPadding,
                vertical: _verticalPadding,
              ),
              child: isCompact
                  ? _buildCompactNavBar(context)
                  : _buildDesktopNavBar(context, l10n),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDesktopNavBar(BuildContext context, AppLocalizations l10n) {
    return Row(
      children: [
        // Logo
        Row(
          children: [
            const Icon(
              Icons.health_and_safety,
              color: AppColors.primary,
              size: 32,
            ),
            const SizedBox(width: 8),
            const Text(
              'HEALTHTRACK',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        const SizedBox(width: 48),

        // Navigation Items
        Expanded(
          child: Row(
            children: [
              _NavItem(
                title: l10n.home,
                isActive: currentPage == 'home',
                onTap: () => _navigateTo(context, 'home'),
              ),
              const SizedBox(width: _navItemSpacing),
              _NavItem(
                title: l10n.patientsManagement,
                isActive: currentPage == 'patients',
                onTap: () => _navigateTo(context, 'patients'),
              ),
              const SizedBox(width: _navItemSpacing),
              _NavItem(
                title: l10n.appointments,
                isActive: currentPage == 'appointments',
                onTap: () => _navigateTo(context, 'appointments'),
              ),
              const SizedBox(width: _navItemSpacing),
              _NavItem(
                title: l10n.reports,
                isActive: currentPage == 'reports',
                onTap: () => _navigateTo(context, 'reports'),
              ),
              const SizedBox(width: _navItemSpacing),
              _NavItem(
                title: l10n.settings,
                isActive: currentPage == 'settings',
                onTap: () => _navigateTo(context, 'settings'),
              ),
            ],
          ),
        ),

        // Right side icons
        const SizedBox(width: 24),
        const LanguageSwitcher(),
        const SizedBox(width: 8),
        IconButton(
          icon: const DoctorNotificationBadge(
            child: Icon(Icons.notifications_outlined),
          ),
          color: AppColors.textSecondary,
          onPressed: () {
            _showNotificationsDialog(context);
          },
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.account_circle_outlined),
          color: AppColors.textSecondary,
          iconSize: 28,
          onPressed: () {
            _showProfileMenu(context);
          },
        ),
      ],
    );
  }

  Widget _buildCompactNavBar(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.health_and_safety, color: AppColors.primary, size: 26),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'HEALTHTRACK',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(width: 4),
        const LanguageSwitcher(),
        IconButton(
          icon: const DoctorNotificationBadge(
            child: Icon(Icons.notifications_outlined),
          ),
          color: AppColors.textSecondary,
          onPressed: () {
            _showNotificationsDialog(context);
          },
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.menu, color: AppColors.textSecondary),
          onSelected: (value) {
            if (value == 'profile') {
              _showProfileMenu(context);
              return;
            }
            _navigateTo(context, value);
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'home',
              child: Text(AppLocalizations.of(context).home),
            ),
            PopupMenuItem<String>(
              value: 'patients',
              child: Text(AppLocalizations.of(context).patientsManagement),
            ),
            PopupMenuItem<String>(
              value: 'appointments',
              child: Text(AppLocalizations.of(context).appointments),
            ),
            PopupMenuItem<String>(
              value: 'reports',
              child: Text(AppLocalizations.of(context).reports),
            ),
            PopupMenuItem<String>(
              value: 'settings',
              child: Text(AppLocalizations.of(context).settings),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'profile',
              child: Text(AppLocalizations.of(context).myProfile),
            ),
          ],
        ),
      ],
    );
  }

  void _showProfileMenu(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final l10n = AppLocalizations.of(context);

    showMenu<void>(
      context: context,
      position: RelativeRect.fromLTRB(
        MediaQuery.of(context).size.width - 200,
        70,
        20,
        0,
      ),
      items: <PopupMenuEntry<void>>[
        PopupMenuItem<void>(
          child: Row(
            children: [
              const Icon(Icons.person, size: 20),
              const SizedBox(width: 8),
              Text(l10n.myProfile),
            ],
          ),
          onTap: () {
            // TODO: Navigate to profile
          },
        ),
        PopupMenuItem<void>(
          child: Row(
            children: [
              const Icon(Icons.settings, size: 20),
              const SizedBox(width: 8),
              Text(l10n.settings),
            ],
          ),
          onTap: () {
            _navigateTo(context, 'settings');
          },
        ),
        const PopupMenuDivider(),
        PopupMenuItem<void>(
          child: Row(
            children: [
              const Icon(Icons.logout, size: 20, color: AppColors.error),
              const SizedBox(width: 8),
              Text(l10n.logout, style: const TextStyle(color: AppColors.error)),
            ],
          ),
          onTap: () {
            Future.microtask(() async {
              await authProvider.logout();
              if (!context.mounted) return;
              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
            });
          },
        ),
      ],
    );
  }

  void _navigateTo(BuildContext context, String page) {
    if (page == currentPage) return;

    final routes = {
      'home': AppRoutes.doctorHome,
      'patients': AppRoutes.doctorPatients,
      'appointments': AppRoutes.doctorAppointments,
      'notifications': AppRoutes.doctorNotifications,
      'reports': AppRoutes.doctorReports,
      'settings': AppRoutes.doctorSettings,
    };

    final routeName = routes[page];
    if (routeName != null) {
      Navigator.pushReplacementNamed(context, routeName);
    }
  }
}

class _NavItem extends StatelessWidget {
  final String title;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    Key? key,
    required this.title,
    required this.isActive,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            color: isActive ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

void _showNotificationsDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (_) => const Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        child: DoctorNotificationsScreen(compact: true),
      ),
    ),
  );
}
