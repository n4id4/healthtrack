import 'package:flutter/material.dart';

import '../utils/app_routes.dart';
import 'doctor_notification_badge.dart';

class DoctorBottomNavBar extends StatelessWidget {
  final String currentPage;

  const DoctorBottomNavBar({super.key, required this.currentPage});

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF3B82F6);
    const inactiveColor = Color(0xFF22262B);

    final items = <_DoctorBottomNavItemData>[
      const _DoctorBottomNavItemData(
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        page: 'home',
      ),
      const _DoctorBottomNavItemData(
        icon: Icons.medical_services_outlined,
        activeIcon: Icons.medical_services,
        page: 'therapies',
      ),
      const _DoctorBottomNavItemData(
        icon: Icons.calendar_month_outlined,
        activeIcon: Icons.calendar_month,
        page: 'appointments',
      ),
      const _DoctorBottomNavItemData(
        icon: Icons.description_outlined,
        activeIcon: Icons.description,
        page: 'reports',
      ),
      const _DoctorBottomNavItemData(
        icon: Icons.notifications_none,
        activeIcon: Icons.notifications,
        page: 'alerts',
      ),
    ];

    return Container(
      height: 74,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDCE4ED))),
        boxShadow: [
          BoxShadow(
            color: Color(0x100E1E2A),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((item) {
          final isActive = item.page == currentPage;
          Widget icon = Icon(
            isActive ? item.activeIcon : item.icon,
            color: isActive ? activeColor : inactiveColor,
            size: 24,
          );
          if (item.page == 'alerts') {
            icon = DoctorNotificationBadge(child: icon);
          }
          return IconButton(
            onPressed: () => _onTap(context, item.page),
            icon: icon,
          );
        }).toList(),
      ),
    );
  }

  void _onTap(BuildContext context, String page) {
    if (page == currentPage) {
      return;
    }

    switch (page) {
      case 'home':
        Navigator.pushReplacementNamed(context, AppRoutes.doctorHome);
        break;
      case 'therapies':
        Navigator.pushReplacementNamed(context, AppRoutes.doctorTherapies);
        break;
      case 'appointments':
        Navigator.pushReplacementNamed(context, AppRoutes.doctorAppointments);
        break;
      case 'reports':
        Navigator.pushNamed(context, AppRoutes.doctorJournal);
        break;
      case 'alerts':
        Navigator.pushNamed(context, AppRoutes.doctorNotifications);
        break;
    }
  }
}

class _DoctorBottomNavItemData {
  final IconData icon;
  final IconData activeIcon;
  final String page;

  const _DoctorBottomNavItemData({
    required this.icon,
    required this.activeIcon,
    required this.page,
  });
}
