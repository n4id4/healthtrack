import 'dart:async';

import 'package:flutter/material.dart';

import '../services/notification_service.dart';

/// Broj nepročitanih doktorovih notifikacija, dijeli se između ekrana i navigacije.
final ValueNotifier<int> doctorUnreadNotificationCount = ValueNotifier<int>(0);

/// Omotava ikonu značkom s brojem nepročitanih notifikacija i periodično ga osvježava.
class DoctorNotificationBadge extends StatefulWidget {
  const DoctorNotificationBadge({super.key, required this.child});

  final Widget child;

  @override
  State<DoctorNotificationBadge> createState() =>
      _DoctorNotificationBadgeState();
}

class _DoctorNotificationBadgeState extends State<DoctorNotificationBadge> {
  final NotificationService _notificationService = NotificationService();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final items = await _notificationService.getRecentDoctorNotifications(
        take: 50,
      );
      doctorUnreadNotificationCount.value = items
          .where((n) => !n.isRead)
          .length;
    } catch (_) {
      // Sljedeći ciklus pokušava ponovo.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: doctorUnreadNotificationCount,
      builder: (context, count, child) => Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: child,
      ),
      child: widget.child,
    );
  }
}
