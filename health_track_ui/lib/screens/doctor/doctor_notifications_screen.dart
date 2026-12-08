import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/notification_model.dart';
import '../../services/notification_service.dart';
import '../../utils/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/doctor_navbar.dart';
import '../../widgets/doctor_bottom_navbar.dart';
import '../../widgets/doctor_notification_badge.dart';

class DoctorNotificationsScreen extends StatefulWidget {
  final bool showAll;
  final bool compact;
  final Future<List<NotificationModel>> Function()? notificationsLoader;

  const DoctorNotificationsScreen({
    super.key,
    this.showAll = false,
    this.compact = false,
    this.notificationsLoader,
  });

  @override
  State<DoctorNotificationsScreen> createState() =>
      _DoctorNotificationsScreenState();
}

class _DoctorNotificationsScreenState extends State<DoctorNotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  List<_DoctorNotificationItem> _notifications = const [];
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
      final loader =
          widget.notificationsLoader ??
          () => _notificationService.getDoctorNotifications(take: 10);
      final notifications = await loader();
      if (!mounted) return;
      setState(() {
        _notifications = notifications.map(_toItem).toList();
      });
      _syncUnreadCount();
    } catch (_) {
      // Sljedeći ciklus pokušava ponovo.
    }
  }

  _DoctorNotificationItem _toItem(NotificationModel notification) =>
      _DoctorNotificationItem(
        kind: _NotificationKind.calendar,
        title: notification.title,
        description: notification.message,
        date: notification.createdAt,
        isRead: notification.isRead,
        id: notification.id,
      );

  void _syncUnreadCount() {
    doctorUnreadNotificationCount.value = _notifications
        .where((item) => !item.isRead)
        .length;
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final notificationsLoader =
          widget.notificationsLoader ??
          () => _notificationService.getDoctorNotifications(take: 10);
      final notifications = await notificationsLoader();

      final mapped = notifications
          .map(
            (notification) => _DoctorNotificationItem(
              kind: _NotificationKind.calendar,
              title: notification.title,
              description: notification.message,
              date: notification.createdAt,
              isRead: notification.isRead,
              id: notification.id,
            ),
          )
          .toList();

      if (!mounted) return;

      setState(() {
        _notifications = mapped;
        _isLoading = false;
      });
      _syncUnreadCount();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobileLayout = MediaQuery.of(context).size.width < 900;
    final showAllNotifications = widget.showAll || isMobileLayout;
    final visibleNotifications = showAllNotifications
        ? _notifications
        : _notifications.take(3).toList();

    final unread = visibleNotifications.where((item) => !item.isRead).toList();
    final read = visibleNotifications.where((item) => item.isRead).toList();

    final body = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 10 : 24,
        vertical: widget.compact ? 8 : 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: _isLoading
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            : _errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_errorMessage!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: _loadNotifications,
                        child: const Text('Pokušaj ponovo'),
                      ),
                    ],
                  ),
                ),
              )
            : Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(widget.compact ? 18 : 22),
                elevation: widget.compact ? 4 : 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isMobileLayout || widget.compact) ...[
                        Text(
                          'Obavještenja',
                          style: TextStyle(
                            fontSize: widget.compact ? 18 : 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_notifications.isEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Nema aktivnih podsjetnika za vaše termine.',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ] else ...[
                        if (unread.isNotEmpty) ...[
                          _SectionHeader(title: 'Novo'),
                          const SizedBox(height: 10),
                          ...unread.map(_buildNotificationTile),
                        ],
                        if (read.isNotEmpty) ...[
                          if (unread.isNotEmpty) const SizedBox(height: 10),
                          _SectionHeader(title: 'Pročitano'),
                          const SizedBox(height: 10),
                          ...read.map(_buildNotificationTile),
                        ],
                      ],
                      if (!showAllNotifications &&
                          _notifications.length > 3) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const DoctorNotificationsScreen(
                                        showAll: true,
                                      ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: const Text(
                              'Pogledaj sve',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );

    if (widget.compact) {
      return body;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isMobileLayout
          ? AppBar(
              title: const Text('Obavještenja'),
              centerTitle: true,
              backgroundColor: AppColors.background,
              elevation: 0,
            )
          : const DoctorNavBar(currentPage: 'notifications'),
      bottomNavigationBar: isMobileLayout
          ? const DoctorBottomNavBar(currentPage: 'alerts')
          : null,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(child: body),
      ),
    );
  }

  Widget _buildNotificationTile(_DoctorNotificationItem item) {
    return GestureDetector(
      onTap: () async {
        if (item.id != null) {
          try {
            await _notificationService.markDoctorNotificationAsRead(item.id!);
          } catch (e) {
            // ignore local marking errors so UI still responds
          }
        }
        if (!mounted) return;
        setState(() {
          item.isRead = true;
        });
        if (doctorUnreadNotificationCount.value > 0) {
          doctorUnreadNotificationCount.value--;
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.divider, width: 1),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                item.kind == _NotificationKind.calendar
                    ? Icons.calendar_today_outlined
                    : Icons.chat_bubble_outline_rounded,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() {
                  _notifications.remove(item);
                });
              },
              icon: const Icon(Icons.close, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day.$month. $hour:$minute';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }
}

class _DoctorNotificationItem {
  final _NotificationKind kind;
  final String title;
  final String description;
  final DateTime date;
  final int? id;
  bool isRead;

  _DoctorNotificationItem({
    required this.kind,
    required this.title,
    required this.description,
    required this.date,
    this.id,
    required this.isRead,
  });
}

enum _NotificationKind { calendar, chat }
