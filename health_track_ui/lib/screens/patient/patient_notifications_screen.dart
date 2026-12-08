import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/notification_model.dart';
import '../../services/notification_service.dart';

/// Broj nepročitanih notifikacija za značku na navigaciji.
final ValueNotifier<int> unreadNotificationCount = ValueNotifier<int>(0);

class PatientNotificationsScreen extends StatefulWidget {
  const PatientNotificationsScreen({super.key});

  @override
  State<PatientNotificationsScreen> createState() =>
      _PatientNotificationsScreenState();
}

class _PatientNotificationsScreenState
    extends State<PatientNotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  List<NotificationModel> _notifications = const [];
  bool _isLoading = true;
  String? _errorMessage;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshSilently(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshSilently() async {
    try {
      final notifications = await _notificationService.getPatientNotifications();
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } catch (_) {
      // Sljedeći ciklus pokušava ponovo.
    }
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final notifications = await _notificationService.getPatientNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _markAsRead(NotificationModel notification) async {
    if (notification.isRead) return;

    setState(() {
      _notifications = _notifications.map((item) {
        if (item.id != notification.id) return item;
        return NotificationModel(
          id: item.id,
          userId: item.userId,
          title: item.title,
          message: item.message,
          type: item.type,
          isRead: true,
          sendEmail: item.sendEmail,
          createdAt: item.createdAt,
          readAt: DateTime.now(),
        );
      }).toList();
    });

    try {
      await _notificationService.markPatientNotificationAsRead(notification.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _notifications = _notifications.map((item) {
          if (item.id != notification.id) return item;
          return NotificationModel(
            id: item.id,
            userId: item.userId,
            title: item.title,
            message: item.message,
            type: item.type,
            isRead: false,
            sendEmail: item.sendEmail,
            createdAt: item.createdAt,
            readAt: null,
          );
        }).toList();
      });
      _showError(e);
    }
  }

  Future<void> _dismiss(NotificationModel notification) async {
    final previousNotifications = _notifications;
    setState(() {
      _notifications = _notifications
          .where((item) => item.id != notification.id)
          .toList();
    });

    try {
      await _notificationService.deletePatientNotification(notification.id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _notifications = previousNotifications);
      _showError(e);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceAll('Exception: ', ''))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = _notifications.where((item) => !item.isRead).toList();
    final read = _notifications.where((item) => item.isRead).toList();
    final unreadTotal = unread.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unreadNotificationCount.value = unreadTotal;
    });

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Row(
            children: [
              const Spacer(),
              const Expanded(
                flex: 4,
                child: Text(
                  'Notifikacije',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 50),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
              ),
            )
          else if (_errorMessage != null)
            Column(
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: _loadNotifications,
                  child: const Text('Pokušaj ponovo'),
                ),
              ],
            )
          else if (_notifications.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 30),
              child: Text(
                'Trenutno nema notifikacija.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF667085), fontSize: 15),
              ),
            )
          else ...[
            if (unread.isNotEmpty) ...[
              const _NotificationSectionHeader('Novo'),
              const SizedBox(height: 6),
              ...unread.map(_buildNotificationTile),
            ],
            if (read.isNotEmpty) ...[
              if (unread.isNotEmpty) const SizedBox(height: 6),
              const _NotificationSectionHeader('Pročitano'),
              const SizedBox(height: 6),
              ...read.map(_buildNotificationTile),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildNotificationTile(NotificationModel notification) {
    final isAppointment =
        notification.title.toLowerCase().contains('pregled') ||
        notification.title.toLowerCase().contains('termin');
    final icon = isAppointment
        ? Icons.calendar_month_outlined
        : Icons.medication_outlined;

    return InkWell(
      onTap: () => _markAsRead(notification),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFE8EEF5), width: 1),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF2F9CFF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: const Color(0xFF2F9CFF), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF344054),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.message,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF667085),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _dismiss(notification),
              icon: const Icon(Icons.close, size: 18, color: Color(0xFF98A2B3)),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationSectionHeader extends StatelessWidget {
  final String title;

  const _NotificationSectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: Color(0xFF111827),
      ),
    );
  }
}
