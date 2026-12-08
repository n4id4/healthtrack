import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/patient_parameter_reading_model.dart';
import '../../services/patient_parameter_service.dart';
import 'parameter_history_screen.dart';

class ParameterDetailScreen extends StatefulWidget {
  final ParameterDetailConfig config;

  const ParameterDetailScreen({
    super.key,
    required this.config,
  });

  @override
  State<ParameterDetailScreen> createState() => _ParameterDetailScreenState();
}

class _ParameterDetailScreenState extends State<ParameterDetailScreen> {
  final PatientParameterService _parameterService = PatientParameterService();

  String _period = 'week';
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
        period: _period,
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
        child: RefreshIndicator(
          onRefresh: _loadHistory,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
            children: [
              _buildTopBar(context),
              const SizedBox(height: 10),
              _buildHeaderCard(context),
              const SizedBox(height: 18),
              _buildPeriodSwitcher(),
              const SizedBox(height: 10),
              _buildChartCard(context),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _openHistoryScreen,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFD6DFEA)),
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF2E7FEA),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text(
                  'Historija unosa',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.chevron_left, color: Color(0xFF2E7FEA), size: 26),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minHeight: 32, minWidth: 32),
        ),
        const SizedBox(width: 2),
        Text(
          AppLocalizations.of(context).parameterOverview,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderCard(BuildContext context) {
    final latestPrimary = _latestFor(widget.config.primaryStorageKey);
    final latestSecondary = widget.config.secondaryStorageKey == null
        ? null
        : _latestFor(widget.config.secondaryStorageKey!);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECF4)),
      ),
      child: Column(
        children: [
          Text(
            widget.config.title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _buildLastUpdatedText(context, latestPrimary, latestSecondary),
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF8A99A8),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _buildMainValue(latestPrimary, latestSecondary),
                        style: const TextStyle(
                          color: Color(0xFF2E7FEA),
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: ' ${widget.config.unitLabel}',
                        style: const TextStyle(
                          color: Color(0xFF7B8794),
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.config.parameterKey != 'heart_rate_variability') ...[
                const SizedBox(width: 4),
                IconButton(
                  onPressed: _openAddReadingDialog,
                  icon: const Icon(
                    Icons.edit,
                    color: Color(0xFF2E7FEA),
                    size: 20,
                  ),
                  splashRadius: 20,
                  tooltip: 'Unesi novi zapis',
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: Color(0xFFE8EEF5)),
        ],
      ),
    );
  }

  Widget _buildPeriodSwitcher() {
    final options = const [
      ('week', 'WEEK'),
      ('month', 'MONTH'),
      ('year', 'YEAR'),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 36),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F1FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (_period == option.$1) {
                    return;
                  }

                  setState(() {
                    _period = option.$1;
                  });

                  _loadHistory();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _period == option.$1 ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _period == option.$1
                        ? const [
                            BoxShadow(
                              color: Color(0x220E1F35),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    option.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: const Color(0xFF2B86EA),
                      fontWeight: _period == option.$1 ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChartCard(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 280,
        child: Center(child: CircularProgressIndicator(color: Color(0xFF3B82F6))),
      );
    }

    if (_errorMessage != null) {
      return Container(
        height: 280,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4ECF4)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _loadHistory,
              child: Text(AppLocalizations.of(context).retry),
            ),
          ],
        ),
      );
    }

    final primarySeries = _history
        .where((e) => e.parameterKey == widget.config.primaryStorageKey)
        .toList();
    final secondarySeries = widget.config.secondaryStorageKey == null
        ? <PatientParameterReadingModel>[]
        : _history.where((e) => e.parameterKey == widget.config.secondaryStorageKey).toList();

    if (primarySeries.isEmpty && secondarySeries.isEmpty) {
      return Container(
        height: 280,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4ECF4)),
        ),
        child: Center(
          child: Text(
            AppLocalizations.of(context).noData,
            style: const TextStyle(color: Color(0xFF7B8A9B), fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return Container(
      height: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECF4)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
      child: CustomPaint(
        painter: _ParameterChartPainter(
          primary: primarySeries,
          secondary: secondarySeries,
          primaryColor: const Color(0xFF2E7FEA),
          secondaryColor: const Color(0xFF1A49C7),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }

  Future<void> _openHistoryScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParameterHistoryScreen(config: widget.config),
      ),
    );

    if (!mounted) {
      return;
    }

    await _loadHistory();
  }

  Future<void> _openAddReadingDialog() async {
    final valueController = TextEditingController();
    final secondaryController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        bool isSaving = false;
        String? error;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Novi unos: ${widget.config.title}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: valueController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: widget.config.primaryLabel,
                        suffixText: widget.config.primaryUnitLabel,
                      ),
                    ),
                    if (widget.config.secondaryStorageKey != null) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: secondaryController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: widget.config.secondaryLabel,
                          suffixText: widget.config.secondaryUnitLabel,
                        ),
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.of(context).pop(false),
                  child: Text(AppLocalizations.of(context).cancel),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final value = double.tryParse(valueController.text.replaceAll(',', '.'));
                          final secondary = widget.config.secondaryStorageKey == null
                              ? null
                              : double.tryParse(secondaryController.text.replaceAll(',', '.'));

                          if (value == null || value <= 0) {
                            setDialogState(() {
                              error = 'Unesite ispravnu vrijednost.';
                            });
                            return;
                          }

                          if (widget.config.secondaryStorageKey != null && (secondary == null || secondary <= 0)) {
                            setDialogState(() {
                              error = 'Unesite obje vrijednosti za krvni pritisak.';
                            });
                            return;
                          }

                          setDialogState(() {
                            error = null;
                            isSaving = true;
                          });

                          try {
                            await _parameterService.addParameterReading(
                              parameterKey: widget.config.parameterKey,
                              value: value,
                              secondaryValue: secondary,
                            );

                            if (!context.mounted) {
                              return;
                            }

                            Navigator.of(context).pop(true);
                          } catch (e) {
                            setDialogState(() {
                              isSaving = false;
                              error = e.toString().replaceAll('Exception: ', '');
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(AppLocalizations.of(context).save),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == true) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zapis uspješno sačuvan.')),
      );

      await _loadHistory();
    }
  }

  PatientParameterReadingModel? _latestFor(String storageKey) {
    PatientParameterReadingModel? latest;

    for (final entry in _history) {
      if (entry.parameterKey != storageKey) {
        continue;
      }

      if (latest == null || entry.recordedAt.isAfter(latest.recordedAt)) {
        latest = entry;
      }
    }

    return latest;
  }

  String _buildMainValue(
    PatientParameterReadingModel? primary,
    PatientParameterReadingModel? secondary,
  ) {
    if (primary == null && secondary == null) {
      return '--';
    }

    if (widget.config.secondaryStorageKey != null) {
      final left = primary == null ? '--' : _formatValue(primary.value);
      final right = secondary == null ? '--' : _formatValue(secondary.value);
      return '$left/$right';
    }

    return primary == null ? '--' : _formatValue(primary.value);
  }

  String _buildLastUpdatedText(
    BuildContext context,
    PatientParameterReadingModel? primary,
    PatientParameterReadingModel? secondary,
  ) {
    final l10n = AppLocalizations.of(context);

    DateTime? latest;
    if (primary != null) {
      latest = primary.recordedAt;
    }
    if (secondary != null && (latest == null || secondary.recordedAt.isAfter(latest))) {
      latest = secondary.recordedAt;
    }

    if (latest == null) {
      return '${l10n.lastUpdated}: ${l10n.noData}';
    }

    return '${l10n.lastUpdated}: ${_formatRelativeTime(context, latest)}';
  }

  String _formatRelativeTime(BuildContext context, DateTime value) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final date = DateTime(value.year, value.month, value.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(date).inDays;

    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

    if (diff == 0) {
      return '${l10n.todayAt} $time';
    }

    if (diff == 1) {
      return '${l10n.yesterdayAt} $time';
    }

    return _formatDateTime(value);
  }

  String _formatDateTime(DateTime value) {
    return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  String _formatValue(double value) {
    if (value % 1 == 0) {
      return value.toStringAsFixed(0);
    }

    return value.toStringAsFixed(1);
  }

}

class ParameterDetailConfig {
  final String parameterKey;
  final String title;
  final String unitLabel;
  final String primaryStorageKey;
  final String primaryLabel;
  final String primaryUnitLabel;
  final String? secondaryStorageKey;
  final String? secondaryLabel;
  final String? secondaryUnitLabel;

  const ParameterDetailConfig({
    required this.parameterKey,
    required this.title,
    required this.unitLabel,
    required this.primaryStorageKey,
    required this.primaryLabel,
    required this.primaryUnitLabel,
    this.secondaryStorageKey,
    this.secondaryLabel,
    this.secondaryUnitLabel,
  });

  factory ParameterDetailConfig.bloodPressure({required String title}) {
    return ParameterDetailConfig(
      parameterKey: 'blood_pressure',
      title: title,
      unitLabel: 'Sys/Dia',
      primaryStorageKey: 'blood_pressure_systolic',
      primaryLabel: 'Sistolički',
      primaryUnitLabel: 'mmHg',
      secondaryStorageKey: 'blood_pressure_diastolic',
      secondaryLabel: 'Dijastolički',
      secondaryUnitLabel: 'mmHg',
    );
  }

  factory ParameterDetailConfig.single({
    required String key,
    required String title,
    required String unit,
  }) {
    return ParameterDetailConfig(
      parameterKey: key,
      title: title,
      unitLabel: unit,
      primaryStorageKey: key,
      primaryLabel: title,
      primaryUnitLabel: unit,
    );
  }
}

class _ParameterChartPainter extends CustomPainter {
  final List<PatientParameterReadingModel> primary;
  final List<PatientParameterReadingModel> secondary;
  final Color primaryColor;
  final Color secondaryColor;

  const _ParameterChartPainter({
    required this.primary,
    required this.secondary,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 26.0;
    const rightPad = 8.0;
    const topPad = 10.0;
    const bottomPad = 20.0;

    final chartRect = Rect.fromLTWH(
      leftPad,
      topPad,
      math.max(1, size.width - leftPad - rightPad),
      math.max(1, size.height - topPad - bottomPad),
    );

    final allValues = [
      ...primary.map((e) => e.value),
      ...secondary.map((e) => e.value),
    ];

    if (allValues.isEmpty) {
      return;
    }

    var minY = allValues.reduce(math.min);
    var maxY = allValues.reduce(math.max);
    if (minY == maxY) {
      minY -= 1;
      maxY += 1;
    }

    final range = maxY - minY;

    final gridPaint = Paint()
      ..color = const Color(0xFFE8EEF5)
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final y = chartRect.top + (chartRect.height * i / 4);
      canvas.drawLine(Offset(chartRect.left, y), Offset(chartRect.right, y), gridPaint);
    }

    for (var i = 0; i <= 4; i++) {
      final x = chartRect.left + (chartRect.width * i / 4);
      canvas.drawLine(Offset(x, chartRect.top), Offset(x, chartRect.bottom), gridPaint);
    }

    _drawSeries(
      canvas,
      chartRect,
      primary,
      minY,
      range,
      primaryColor,
    );

    if (secondary.isNotEmpty) {
      _drawSeries(
        canvas,
        chartRect,
        secondary,
        minY,
        range,
        secondaryColor,
      );
    }
  }

  void _drawSeries(
    Canvas canvas,
    Rect chartRect,
    List<PatientParameterReadingModel> series,
    double minY,
    double range,
    Color color,
  ) {
    if (series.isEmpty) {
      return;
    }

    final points = <Offset>[];
    final denominator = math.max(1, series.length - 1);

    for (var i = 0; i < series.length; i++) {
      final x = chartRect.left + (chartRect.width * i / denominator);
      final normalizedY = (series[i].value - minY) / range;
      final y = chartRect.bottom - (chartRect.height * normalizedY);
      points.add(Offset(x, y));
    }

    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = color;
    for (final point in points) {
      canvas.drawCircle(point, 2.8, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParameterChartPainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
