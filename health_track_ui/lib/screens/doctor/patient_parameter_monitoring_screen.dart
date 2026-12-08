import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../models/patient_model.dart';
import '../../models/patient_parameter_reading_model.dart';
import '../../services/patient_parameter_service.dart';
import '../../services/patient_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/breadcrumb_helpers.dart';
import '../../widgets/breadcrumb.dart';
import '../../widgets/doctor_navbar.dart';

class PatientParameterMonitoringScreen extends StatefulWidget {
  final String initialPatientId;

  const PatientParameterMonitoringScreen({
    super.key,
    required this.initialPatientId,
  });

  @override
  State<PatientParameterMonitoringScreen> createState() =>
      _PatientParameterMonitoringScreenState();
}

class _PatientParameterMonitoringScreenState
    extends State<PatientParameterMonitoringScreen> {
  final PatientService _service = PatientService();
  final PatientParameterService _parameterService = PatientParameterService();
  List<PatientModel> _patients = const [];
  List<PatientParameterReadingModel> _readings = const [];
  String? _selectedPatientId;
  String _selectedParameter = 'blood_pressure';
  String _period = 'week';
  bool _loadingPatients = true;
  bool _loadingReadings = false;
  String? _error;

  static const _parameters = <String, String>{
    'blood_pressure': 'Krvni pritisak',
    'heart_rate': 'Srčani ritam',
    'heart_rate_variability': 'Varijabilnost srčanog ritma',
    'oxygen_saturation': 'Saturacija kisika',
    'body_temperature': 'Tjelesna temperatura',
    'body_weight': 'Težina',
    'body_height': 'Visina',
  };

  @override
  void initState() {
    super.initState();
    _selectedPatientId = widget.initialPatientId;
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await _service.getPatients();
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _selectedPatientId ??= patients.isNotEmpty ? patients.first.id : null;
        _loadingPatients = false;
      });
      await _loadReadings();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPatients = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _loadReadings() async {
    final patientId = _selectedPatientId;
    if (patientId == null) return;
    setState(() {
      _loadingReadings = true;
      _error = null;
    });
    try {
      final readings = await _parameterService.getPatientParameterReadings(
        patientId,
        _selectedParameter,
        period: _period,
      );
      if (!mounted) return;
      setState(() {
        _readings = readings;
        _loadingReadings = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingReadings = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  PatientModel? get _selectedPatient {
    for (final patient in _patients) {
      if (patient.id == _selectedPatientId) return patient;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final patient = _selectedPatient;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const DoctorNavBar(currentPage: 'patients'),
      body: _loadingPatients
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Breadcrumb(
                    items: BreadcrumbHelpers.forPatientDetails(
                      context,
                      patient?.fullName ?? 'Praćenje parametara',
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Praćenje medicinskih parametara',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      SizedBox(
                        width: 300,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedPatientId,
                          decoration: const InputDecoration(
                            labelText: 'Odaberi pacijenta',
                            border: OutlineInputBorder(),
                          ),
                          items: _patients
                              .map(
                                (patient) => DropdownMenuItem<String>(
                                  value: patient.id,
                                  child: Text(patient.fullName),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            setState(() => _selectedPatientId = value);
                            _loadReadings();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 280,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedParameter,
                          decoration: const InputDecoration(
                            labelText: 'Odaberi parametar',
                            border: OutlineInputBorder(),
                          ),
                          items: _parameters.entries
                              .map(
                                (entry) => DropdownMenuItem<String>(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _selectedParameter = value);
                            _loadReadings();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      DropdownButton<String>(
                        value: _period,
                        items: const [
                          DropdownMenuItem(
                            value: 'week',
                            child: Text('Sedmica'),
                          ),
                          DropdownMenuItem(
                            value: 'month',
                            child: Text('Mjesec'),
                          ),
                          DropdownMenuItem(
                            value: 'year',
                            child: Text('Godina'),
                          ),
                          DropdownMenuItem(value: 'all', child: Text('Sve')),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _period = value);
                          _loadReadings();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  Container(
                    height: 420,
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFDDE4EC)),
                    ),
                    child: _loadingReadings
                        ? const Center(child: CircularProgressIndicator())
                        : _readings.isEmpty
                        ? const Center(
                            child: Text('Nema podataka za odabrani parametar.'),
                          )
                        : CustomPaint(
                            painter: _MonitoringChartPainter(
                              readings: _readings,
                              secondary: _selectedParameter == 'blood_pressure',
                            ),
                          ),
                  ),
                  if (patient != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Pacijent: ${patient.fullName}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _MonitoringChartPainter extends CustomPainter {
  final List<PatientParameterReadingModel> readings;
  final bool secondary;

  const _MonitoringChartPainter({
    required this.readings,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final chart = Rect.fromLTWH(
      secondary ? 54 : 46,
      42,
      size.width - (secondary ? 108 : 70),
      size.height - 76,
    );
    final gridPaint = Paint()
      ..color = const Color(0xFFE5EAF0)
      ..strokeWidth = 1;

    for (var i = 0; i <= 5; i++) {
      final y = chart.top + chart.height * i / 5;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }

    if (secondary) {
      final systolic = readings
          .where((reading) => reading.parameterKey == 'blood_pressure_systolic')
          .toList();
      final diastolic = readings
          .where(
            (reading) => reading.parameterKey == 'blood_pressure_diastolic',
          )
          .toList();

      _drawSeries(
        canvas,
        chart,
        systolic,
        const Color(0xFF2196F3),
        _rangeFor(systolic),
      );
      _drawSeries(
        canvas,
        chart,
        diastolic,
        const Color(0xFF1A49C7),
        _rangeFor(diastolic),
      );

      _drawAxisLabel(
        canvas,
        'Sistolni pritisak',
        chart.left - 44,
        chart.center.dy,
      );
      _drawAxisLabel(
        canvas,
        'Dijastolni pritisak',
        chart.right + 10,
        chart.center.dy,
      );
      _drawLegend(canvas, chart);
      return;
    }

    final values = readings.map((reading) => reading.value).toList();
    if (values.isEmpty) return;
    final range = _rangeForValues(values);
    _drawSeries(canvas, chart, readings, const Color(0xFF1A49C7), range);
    _drawAxisLabel(canvas, 'Vrijednost', 4, chart.top);
  }

  ({double min, double max}) _rangeFor(
    List<PatientParameterReadingModel> values,
  ) {
    return _rangeForValues(values.map((reading) => reading.value).toList());
  }

  ({double min, double max}) _rangeForValues(List<double> values) {
    if (values.isEmpty) return (min: 0, max: 1);
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    if ((max - min).abs() < 0.001) return (min: min - 1, max: max + 1);
    return (min: min, max: max);
  }

  void _drawSeries(
    Canvas canvas,
    Rect chart,
    List<PatientParameterReadingModel> series,
    Color color,
    ({double min, double max}) range,
  ) {
    if (series.isEmpty) return;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final pointPaint = Paint()..color = color;
    final path = Path();
    final valueRange = range.max - range.min;

    for (var i = 0; i < series.length; i++) {
      final x = series.length == 1
          ? chart.center.dx
          : chart.left + chart.width * i / (series.length - 1);
      final y =
          chart.bottom -
          ((series[i].value - range.min) / valueRange) * chart.height;
      final point = Offset(x, y);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(point, 4, pointPaint);
    }
    canvas.drawPath(path, linePaint);

    _drawValueLabel(canvas, range.min, Offset(8, chart.bottom - 8));
    _drawValueLabel(canvas, range.max, Offset(8, chart.top - 8));
  }

  void _drawValueLabel(Canvas canvas, double value, Offset offset) {
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    textPainter.text = TextSpan(
      text: _format(value),
      style: const TextStyle(fontSize: 11, color: Colors.black54),
    );
    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  void _drawAxisLabel(Canvas canvas, String label, double x, double y) {
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    textPainter.text = TextSpan(
      text: label,
      style: const TextStyle(fontSize: 10, color: Colors.black54),
    );
    textPainter.layout();
    canvas.save();
    canvas.translate(x, y + textPainter.width / 2);
    canvas.rotate(-math.pi / 2);
    textPainter.paint(canvas, Offset(0, 0));
    canvas.restore();
  }

  void _drawLegend(Canvas canvas, Rect chart) {
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    final items = [
      ('Sistolni pritisak', const Color(0xFF2196F3)),
      ('Dijastolni pritisak', const Color(0xFF1A49C7)),
    ];
    var x = chart.right - 205;
    for (final item in items) {
      canvas.drawCircle(Offset(x, 18), 6, Paint()..color = item.$2);
      textPainter.text = TextSpan(
        text: item.$1,
        style: const TextStyle(fontSize: 10, color: Colors.black87),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x + 10, 11));
      x += textPainter.width + 28;
    }
  }

  String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  @override
  bool shouldRepaint(covariant _MonitoringChartPainter oldDelegate) =>
      oldDelegate.readings != readings;
}
