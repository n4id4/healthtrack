import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/patient_parameter_reading_model.dart';
import '../../services/patient_parameter_service.dart';
import 'parameter_detail_screen.dart';

class ParameterHistoryScreen extends StatefulWidget {
  final ParameterDetailConfig config;

  const ParameterHistoryScreen({
    super.key,
    required this.config,
  });

  @override
  State<ParameterHistoryScreen> createState() => _ParameterHistoryScreenState();
}

class _ParameterHistoryScreenState extends State<ParameterHistoryScreen> {
  final PatientParameterService _parameterService = PatientParameterService();

  bool _isLoading = true;
  String? _errorMessage;
  List<PatientParameterReadingModel> _history = const [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final history = await _parameterService.getParameterReadings(
        widget.config.parameterKey,
        period: 'all',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _history = history;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FC),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.chevron_left, color: Color(0xFF2E7FEA), size: 24),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Text(
                    'Nazad',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'Historija unosa',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.config.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2E7FEA),
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildContent(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loadHistory,
                child: Text(AppLocalizations.of(context).retry),
              ),
            ],
          ),
        ),
      );
    }

    final items = _buildHistoryItems();
    if (items.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).noData,
          style: const TextStyle(
            color: Color(0xFF7B8A9B),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFDCE4EE)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x160E1F35),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          itemCount: items.length,
          separatorBuilder: (_, index) => const Divider(color: Color(0xFFE7EDF4), height: 24),
          itemBuilder: (context, index) {
            final item = items[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDateShort(item.recordedAt),
                  style: const TextStyle(
                    color: Color(0xFF9AA6B2),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 1),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: item.valueLabel,
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          letterSpacing: -0.2,
                        ),
                      ),
                      TextSpan(
                        text: ' ${item.unitLabel}',
                        style: const TextStyle(
                          color: Color(0xFF7C8794),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<_HistoryItem> _buildHistoryItems() {
    final sorted = [..._history]..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    if (widget.config.secondaryStorageKey == null) {
      return sorted
          .where((e) => e.parameterKey == widget.config.primaryStorageKey)
          .map(
            (e) => _HistoryItem(
              recordedAt: e.recordedAt,
              valueLabel: _formatValue(e.value),
              unitLabel: widget.config.primaryUnitLabel,
            ),
          )
          .toList();
    }

    final primaryByTime = <String, PatientParameterReadingModel>{};
    final secondaryByTime = <String, PatientParameterReadingModel>{};

    for (final entry in sorted) {
      final key = _normalizeTimeKey(entry.recordedAt);
      if (entry.parameterKey == widget.config.primaryStorageKey) {
        primaryByTime[key] = entry;
      } else if (entry.parameterKey == widget.config.secondaryStorageKey) {
        secondaryByTime[key] = entry;
      }
    }

    final allKeys = {...primaryByTime.keys, ...secondaryByTime.keys}.toList()
      ..sort((a, b) => b.compareTo(a));

    return allKeys.map((key) {
      final primary = primaryByTime[key];
      final secondary = secondaryByTime[key];
      final date = (primary ?? secondary)!.recordedAt;
      final left = primary == null ? '--' : _formatValue(primary.value);
      final right = secondary == null ? '--' : _formatValue(secondary.value);

      return _HistoryItem(
        recordedAt: date,
        valueLabel: '$left/$right',
        unitLabel: widget.config.unitLabel,
      );
    }).toList();
  }

  String _normalizeTimeKey(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}'
        '${value.month.toString().padLeft(2, '0')}'
        '${value.day.toString().padLeft(2, '0')}'
        '${value.hour.toString().padLeft(2, '0')}'
        '${value.minute.toString().padLeft(2, '0')}';
  }

  String _formatDateShort(DateTime value) {
    return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  String _formatValue(double value) {
    if (value % 1 == 0) {
      return value.toStringAsFixed(0);
    }

    return value.toStringAsFixed(1);
  }
}

class _HistoryItem {
  final DateTime recordedAt;
  final String valueLabel;
  final String unitLabel;

  const _HistoryItem({
    required this.recordedAt,
    required this.valueLabel,
    required this.unitLabel,
  });
}
