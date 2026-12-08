import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../models/patient_model.dart';
import '../../models/patient_parameter_reading_model.dart';
import '../../services/patient_parameter_service.dart';
import '../../services/patient_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/report_exporter.dart';
import '../../widgets/doctor_navbar.dart';
import 'appointment_analytics_screen.dart';

class _ReportParameter {
  final String key;
  final String title;
  final String unit;
  final Color color;

  const _ReportParameter(this.key, this.title, this.unit, this.color);
}

const _reportParameters = <_ReportParameter>[
  _ReportParameter(
    'blood_pressure',
    'Krvni pritisak',
    'mmHg',
    Color(0xFF1976D2),
  ),
  _ReportParameter('heart_rate', 'Srčani ritam', 'BPM', Color(0xFFE05263)),
  _ReportParameter(
    'heart_rate_variability',
    'Varijabilnost srčanog ritma',
    'ms',
    Color(0xFF7C5CC4),
  ),
  _ReportParameter(
    'oxygen_saturation',
    'Saturacija kisika',
    '%',
    Color(0xFF20A486),
  ),
  _ReportParameter(
    'body_temperature',
    'Tjelesna temperatura',
    '°C',
    Color(0xFFF09A38),
  ),
  _ReportParameter('body_weight', 'Težina', 'kg', Color(0xFF3695C8)),
  _ReportParameter('body_height', 'Visina', 'cm', Color(0xFF6B9B4A)),
];

class DoctorReportsScreen extends StatefulWidget {
  const DoctorReportsScreen({super.key});

  @override
  State<DoctorReportsScreen> createState() => _DoctorReportsScreenState();
}

class _DoctorReportsScreenState extends State<DoctorReportsScreen> {
  final PatientService _service = PatientService();
  final PatientParameterService _parameterService = PatientParameterService();
  List<PatientModel> _patients = const [];
  String? _selectedPatientId;
  String _period = 'month';
  Set<String> _selectedParameters = _reportParameters
      .map((parameter) => parameter.key)
      .toSet();
  Map<String, List<PatientParameterReadingModel>> _readings = const {};
  Map<String, String> _parameterErrors = const {};
  bool _loadingPatients = true;
  bool _loadingReadings = false;
  bool _showAppointmentAnalytics = false;
  String? _pageError;

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await _service.getPatients();
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _selectedPatientId = patients.isEmpty ? null : patients.first.id;
        _loadingPatients = false;
      });
      if (patients.isNotEmpty) await _loadReadings();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPatients = false;
        _pageError = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _loadReadings() async {
    final patientId = _selectedPatientId;
    if (patientId == null || _selectedParameters.isEmpty) {
      setState(() {
        _readings = const {};
        _parameterErrors = const {};
        _loadingReadings = false;
      });
      return;
    }

    final parameters = _reportParameters
        .where((parameter) => _selectedParameters.contains(parameter.key))
        .toList();
    setState(() {
      _loadingReadings = true;
      _pageError = null;
      _parameterErrors = const {};
    });

    final readings = <String, List<PatientParameterReadingModel>>{};
    final errors = <String, String>{};
    await Future.wait(
      parameters.map((parameter) async {
        try {
          readings[parameter.key] = await _parameterService
              .getPatientParameterReadings(
                patientId,
                parameter.key,
                period: _period,
              );
        } catch (e) {
          errors[parameter.key] = e.toString().replaceAll('Exception: ', '');
        }
      }),
    );

    if (!mounted) return;
    setState(() {
      _readings = readings;
      _parameterErrors = errors;
      _loadingReadings = false;
    });
  }

  PatientModel? get _selectedPatient {
    for (final patient in _patients) {
      if (patient.id == _selectedPatientId) return patient;
    }
    return null;
  }

  bool get _canExport =>
      !_loadingReadings &&
      _selectedPatient != null &&
      _selectedParameters.isNotEmpty;

  String get _periodLabel => switch (_period) {
    'week' => 'Sedmica',
    'month' => 'Mjesec',
    'year' => 'Godina',
    _ => 'Sve vrijeme',
  };

  Future<void> _export(String format) async {
    final patient = _selectedPatient;
    if (patient == null) return;
    final messenger = ScaffoldMessenger.of(context);

    try {
      final data = ReportData(
        patientName: patient.fullName,
        periodLabel: _periodLabel,
        generatedAt: DateTime.now(),
        sections: _reportParameters
            .where((p) => _selectedParameters.contains(p.key))
            .map((p) {
              final readings =
                  _readings[p.key] ?? const <PatientParameterReadingModel>[];
              List<ReportRow> rowsFor(bool Function(String key) match) =>
                  readings
                      .where((r) => match(r.parameterKey))
                      .map((r) => ReportRow(r.recordedAt, r.value))
                      .toList()
                    ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
              final series = p.key == 'blood_pressure'
                  ? [
                      ReportSeries(
                        'Sistolički',
                        0xFF1976D2,
                        rowsFor((k) => k == 'blood_pressure_systolic'),
                      ),
                      ReportSeries(
                        'Dijastolički',
                        0xFF40A3E8,
                        rowsFor((k) => k == 'blood_pressure_diastolic'),
                      ),
                    ]
                  : [
                      ReportSeries(
                        p.title,
                        p.color.toARGB32(),
                        rowsFor((_) => true),
                      ),
                    ];
              return ReportSection(
                title: p.title,
                unit: p.unit,
                series: series,
                error: _parameterErrors[p.key],
              );
            })
            .toList(),
      );

      final bytes = format == 'pdf'
          ? await ReportExporter.buildPdf(data)
          : await ReportExporter.buildDocx(data);
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final safeName = patient.fullName.replaceAll(RegExp(r'\s+'), '_');
      final path = await ReportExporter.save(
        bytes,
        'Izvjestaj_${safeName}_$stamp.$format',
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Izvještaj je spremljen: $path')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Export nije uspio: ${e.toString().replaceAll('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  void _toggleParameter(String key) {
    setState(() {
      if (_selectedParameters.contains(key)) {
        _selectedParameters = {..._selectedParameters}..remove(key);
      } else {
        _selectedParameters = {..._selectedParameters, key};
      }
    });
    _loadReadings();
  }

  void _selectAllParameters() {
    setState(() {
      _selectedParameters = _reportParameters
          .map((parameter) => parameter.key)
          .toSet();
    });
    _loadReadings();
  }

  @override
  Widget build(BuildContext context) {
    final selectedPatient = _selectedPatient;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: const DoctorNavBar(currentPage: 'reports'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Zdravstveni parametri'),
                  selected: !_showAppointmentAnalytics,
                  onSelected: (_) =>
                      setState(() => _showAppointmentAnalytics = false),
                ),
                ChoiceChip(
                  label: const Text('Statistika termina'),
                  selected: _showAppointmentAnalytics,
                  onSelected: (_) =>
                      setState(() => _showAppointmentAnalytics = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: _showAppointmentAnalytics
                ? const AppointmentAnalyticsScreen()
                : _loadingPatients
                ? const Center(child: CircularProgressIndicator())
                : _pageError != null
                ? _PageError(message: _pageError!, onRetry: _loadPatients)
                : _patients.isEmpty
                ? const Center(child: Text('Nema dostupnih pacijenata.'))
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final available = constraints.maxWidth - 56;
                      final columns = available >= 1500
                          ? 4
                          : available >= 950
                          ? 3
                          : available >= 600
                          ? 2
                          : 1;
                      final cardWidth =
                          (available - 20 * (columns - 1)) / columns;

                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(28, 24, 28, 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Izvještaji i analitika',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF17212F),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              selectedPatient == null
                                  ? 'Pregled zdravstvenih mjerenja pacijenata.'
                                  : 'Pregled mjerenja za ${selectedPatient.fullName}.',
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildFilters(context),
                            const SizedBox(height: 22),
                            if (_selectedParameters.isEmpty)
                              const _EmptySelection()
                            else if (_loadingReadings)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 70),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              Wrap(
                                spacing: 20,
                                runSpacing: 20,
                                children: _reportParameters
                                    .where(
                                      (parameter) => _selectedParameters
                                          .contains(parameter.key),
                                    )
                                    .map(
                                      (parameter) => SizedBox(
                                        width: cardWidth,
                                        child: _ParameterChartCard(
                                          parameter: parameter,
                                          readings:
                                              _readings[parameter.key] ??
                                              const [],
                                          error:
                                              _parameterErrors[parameter.key],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1E7EF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100E1E2A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedPatientId,
              decoration: const InputDecoration(
                labelText: 'Pacijent',
                prefixIcon: Icon(Icons.person_outline),
              ),
              items: _patients
                  .map(
                    (patient) => DropdownMenuItem(
                      value: patient.id,
                      child: Text(patient.fullName),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _selectedPatientId = value);
                _loadReadings();
              },
            ),
          ),
          SizedBox(
            width: 250,
            child: PopupMenuButton<String>(
              tooltip: 'Odaberi parametre',
              onSelected: (value) {
                if (value == '__all__') {
                  _selectAllParameters();
                } else {
                  _toggleParameter(value);
                }
              },
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  value: '__all__',
                  checked:
                      _selectedParameters.length == _reportParameters.length,
                  child: const Text('Svi parametri'),
                ),
                ..._reportParameters.map(
                  (parameter) => CheckedPopupMenuItem<String>(
                    value: parameter.key,
                    checked: _selectedParameters.contains(parameter.key),
                    child: Text(parameter.title),
                  ),
                ),
              ],
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Parametri',
                  prefixIcon: Icon(Icons.tune),
                  suffixIcon: Icon(Icons.arrow_drop_down),
                ),
                child: Text(
                  _selectedParameters.length == _reportParameters.length
                      ? 'Svi parametri'
                      : '${_selectedParameters.length} od ${_reportParameters.length} odabrano',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 190,
            child: DropdownButtonFormField<String>(
              initialValue: _period,
              decoration: const InputDecoration(
                labelText: 'Period',
                prefixIcon: Icon(Icons.date_range),
              ),
              items: const [
                DropdownMenuItem(value: 'week', child: Text('Sedmica')),
                DropdownMenuItem(value: 'month', child: Text('Mjesec')),
                DropdownMenuItem(value: 'year', child: Text('Godina')),
                DropdownMenuItem(value: 'all', child: Text('Sve vrijeme')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _period = value);
                _loadReadings();
              },
            ),
          ),
          OutlinedButton.icon(
            onPressed: _canExport ? () => _export('pdf') : null,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Export PDF'),
          ),
          OutlinedButton.icon(
            onPressed: _canExport ? () => _export('docx') : null,
            icon: const Icon(Icons.description_outlined),
            label: const Text('Export DOCX'),
          ),
        ],
      ),
    );
  }
}

class _ParameterChartCard extends StatelessWidget {
  final _ReportParameter parameter;
  final List<PatientParameterReadingModel> readings;
  final String? error;

  const _ParameterChartCard({
    required this.parameter,
    required this.readings,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final sorted = [...readings]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final systolic = sorted
        .where((reading) => reading.parameterKey == 'blood_pressure_systolic')
        .toList();
    final diastolic = sorted
        .where((reading) => reading.parameterKey == 'blood_pressure_diastolic')
        .toList();
    final isBloodPressure = parameter.key == 'blood_pressure';
    final series = isBloodPressure
        ? [
            _ChartSeries('Sistolički', systolic, const Color(0xFF1976D2)),
            _ChartSeries('Dijastolički', diastolic, const Color(0xFF40A3E8)),
          ]
        : [_ChartSeries(parameter.title, sorted, parameter.color)];
    final visibleCount = series.fold<int>(
      0,
      (count, item) => count + item.values.length,
    );

    return Container(
      height: 330,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE1E7EF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100E1E2A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            parameter.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF17212F),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            error != null
                ? 'Podaci nisu dostupni'
                : '$visibleCount mjerenja · ${parameter.unit}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF8290A0)),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: error != null
                ? Center(
                    child: Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  )
                : visibleCount == 0
                ? const Center(
                    child: Text(
                      'Nema mjerenja za odabrani period.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF8290A0)),
                    ),
                  )
                : CustomPaint(
                    painter: _TrendChartPainter(
                      series: series
                          .where((item) => item.values.isNotEmpty)
                          .toList(),
                      unit: parameter.unit,
                    ),
                    child: const SizedBox.expand(),
                  ),
          ),
          if (isBloodPressure && visibleCount > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              children: series
                  .where((item) => item.values.isNotEmpty)
                  .map(
                    (item) =>
                        _ChartLegend(color: item.color, title: item.title),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartSeries {
  final String title;
  final List<PatientParameterReadingModel> values;
  final Color color;

  const _ChartSeries(this.title, this.values, this.color);
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String title;

  const _ChartLegend({required this.color, required this.title});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        title,
        style: const TextStyle(fontSize: 11, color: Color(0xFF526173)),
      ),
    ],
  );
}

class _TrendChartPainter extends CustomPainter {
  final List<_ChartSeries> series;
  final String unit;

  const _TrendChartPainter({required this.series, required this.unit});

  @override
  void paint(Canvas canvas, Size size) {
    const left = 42.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 34.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 0 || chart.height <= 0) return;

    final all = series.expand((item) => item.values).toList();
    final minValue = all.map((item) => item.value).reduce(math.min);
    final maxValue = all.map((item) => item.value).reduce(math.max);
    final spread = maxValue - minValue;
    final padding = spread == 0
        ? math.max(maxValue.abs() * 0.12, 1)
        : spread * 0.18;
    final low = minValue - padding;
    final high = maxValue + padding;
    final range = high - low;

    final gridPaint = Paint()
      ..color = const Color(0xFFE9EEF4)
      ..strokeWidth = 1;
    final axisStyle = const TextStyle(fontSize: 10, color: Color(0xFF8290A0));
    final valuePainter = TextPainter(textDirection: TextDirection.ltr);

    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final value = low + range * i / 4;
      valuePainter.text = TextSpan(
        text: value.toStringAsFixed(0),
        style: axisStyle,
      );
      valuePainter.layout();
      valuePainter.paint(
        canvas,
        Offset(
          chart.left - valuePainter.width - 7,
          y - valuePainter.height / 2,
        ),
      );
    }

    final dates = all.map((item) => item.recordedAt).toList()
      ..sort((a, b) => a.compareTo(b));
    final first = dates.first;
    final last = dates.last;
    final datePainter = TextPainter(textDirection: TextDirection.ltr);
    final dateFormat =
        '${first.day.toString().padLeft(2, '0')}.${first.month.toString().padLeft(2, '0')}';
    datePainter.text = TextSpan(text: dateFormat, style: axisStyle);
    datePainter.layout();
    datePainter.paint(canvas, Offset(chart.left, chart.bottom + 8));
    if (last != first) {
      datePainter.text = TextSpan(
        text:
            '${last.day.toString().padLeft(2, '0')}.${last.month.toString().padLeft(2, '0')}',
        style: axisStyle,
      );
      datePainter.layout();
      datePainter.paint(
        canvas,
        Offset(chart.right - datePainter.width, chart.bottom + 8),
      );
    }

    final timeStart = first.millisecondsSinceEpoch.toDouble();
    final timeRange =
        (last.millisecondsSinceEpoch - first.millisecondsSinceEpoch).toDouble();
    for (final item in series) {
      final ordered = [...item.values]
        ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
      final points = ordered.map((reading) {
        final xFraction = timeRange == 0
            ? (ordered.length <= 1
                  ? 0.5
                  : ordered.indexOf(reading) / (ordered.length - 1))
            : (reading.recordedAt.millisecondsSinceEpoch - timeStart) /
                  timeRange;
        final yFraction = (reading.value - low) / range;
        return Offset(
          chart.left + chart.width * xFraction,
          chart.bottom - chart.height * yFraction,
        );
      }).toList();
      if (points.length > 1) {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = item.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      final dotPaint = Paint()..color = item.color;
      for (final point in points) {
        canvas.drawCircle(point, 4, dotPaint);
        canvas.drawCircle(point, 1.8, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.unit != unit;
}

class _EmptySelection extends StatelessWidget {
  const _EmptySelection();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(36),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Text(
      'Odaberite barem jedan parametar za prikaz grafa.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Color(0xFF64748B)),
    ),
  );
}

class _PageError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _PageError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Pokušaj ponovo'),
          ),
        ],
      ),
    ),
  );
}
