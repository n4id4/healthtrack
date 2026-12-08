import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/appointment_analytics_service.dart';
import '../../utils/appointment_analytics_exporter.dart';

const appointmentWeekdays = ['Pon', 'Uto', 'Sri', 'Čet', 'Pet', 'Sub', 'Ned'];
const statusColors = [Color(0xff2563eb), Color(0xff16a34a), Color(0xffe05263), Color(0xffa47419)];

String appointmentStatus(String value) {
  switch (value.trim().toLowerCase()) {
    case 'zakazano':
    case 'scheduled':
      return 'Zakazano';
    case 'obavljeno':
    case 'completed':
      return 'Obavljeno';
    case 'otkazano':
    case 'otkazan':
    case 'cancelled':
    case 'canceled':
      return 'Otkazano';
    default:
      return 'Ostalo';
  }
}

class AppointmentAnalyticsScreen extends StatefulWidget {
  const AppointmentAnalyticsScreen({super.key, this.service});
  final AppointmentAnalyticsService? service;

  @override
  State<AppointmentAnalyticsScreen> createState() => _AppointmentAnalyticsScreenState();
}

class _AppointmentAnalyticsScreenState extends State<AppointmentAnalyticsScreen> {
  late final AppointmentAnalyticsService service = widget.service ?? AppointmentAnalyticsService();
  late DateTimeRange period;
  int? weekday;
  AppointmentAnalytics? data;
  String? error;
  bool loading = false;
  bool exporting = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    final now = DateUtils.dateOnly(DateTime.now());
    period = DateTimeRange(start: DateTime(now.year, now.month, now.day - 29), end: now);
    _load();
  }

  Future<void> _load() async {
    final request = ++generation;
    setState(() { loading = true; error = null; });
    try {
      final result = await service.getAnalytics(period.start, DateTime(period.end.year, period.end.month, period.end.day + 1));
      if (!mounted || request != generation) return;
      setState(() { data = result; loading = false; });
    } catch (e) {
      if (!mounted || request != generation) return;
      setState(() { data = null; loading = false; error = e.toString().replaceAll('Exception: ', ''); });
    }
  }

  Future<void> _selectPeriod() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: period,
      helpText: 'Odaberite period termina',
    );
    if (!mounted || range == null) return;
    final startDay = DateTime.utc(range.start.year, range.start.month, range.start.day);
    final endDay = DateTime.utc(range.end.year, range.end.month, range.end.day);
    if (endDay.difference(startDay).inDays > 365) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Odaberite period do 366 dana.')));
      return;
    }
    setState(() => period = range);
    await _load();
  }

  AppointmentAnalyticsSummary get summary {
    final appointments = data!.appointments.where((a) => weekday == null || a.date.weekday == weekday).toList();
    final statuses = <String, int>{'Zakazano': 0, 'Obavljeno': 0, 'Otkazano': 0, 'Ostalo': 0};
    final days = List<int>.filled(7, 0);
    for (final item in appointments) {
      final status = appointmentStatus(item.status);
      statuses[status] = statuses[status]! + 1;
      days[item.date.weekday - 1]++;
    }
    return AppointmentAnalyticsSummary(
      department: data!.department,
      period: '${DateFormat('dd.MM.yyyy').format(period.start)} - ${DateFormat('dd.MM.yyyy').format(period.end)}',
      weekday: weekday == null ? 'Svi dani' : appointmentWeekdays[weekday! - 1],
      statuses: statuses,
      days: days,
      total: appointments.length,
    );
  }

  Future<void> _export(bool pdf) async {
    final snapshot = summary;
    setState(() => exporting = true);
    try {
      final bytes = pdf ? await AppointmentAnalyticsExporter.pdf(snapshot) : await AppointmentAnalyticsExporter.docx(snapshot);
      final path = await AppointmentAnalyticsExporter.save(bytes, pdf ? 'pdf' : 'docx');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Izvještaj je spremljen: $path')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Izvoz nije uspio: ${e.toString().replaceAll('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Nije moguće učitati statistiku: $error'),
        TextButton(onPressed: _load, child: const Text('Pokušaj ponovo')),
      ]));
    }
    final result = summary;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Statistika mojih termina', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text('Odjel: ${result.department.trim().isEmpty ? 'Nije naveden' : result.department}'),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(onPressed: _selectPeriod, icon: const Icon(Icons.date_range), label: Text(result.period)),
          SizedBox(width: 180, child: DropdownButtonFormField<int>(
            initialValue: weekday,
            decoration: const InputDecoration(labelText: 'Dan u sedmici'),
            items: [
              const DropdownMenuItem<int>(value: null, child: Text('Svi dani')),
              for (var i = 0; i < 7; i++) DropdownMenuItem(value: i + 1, child: Text(appointmentWeekdays[i])),
            ],
            onChanged: (value) => setState(() => weekday = value),
          )),
          OutlinedButton.icon(onPressed: exporting ? null : () => _export(true), icon: const Icon(Icons.picture_as_pdf), label: const Text('Export PDF')),
          OutlinedButton.icon(onPressed: exporting ? null : () => _export(false), icon: const Icon(Icons.description), label: const Text('Export DOCX')),
        ]),
        const SizedBox(height: 18),
        Text('Ukupno termina: ${result.total}', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (result.total == 0) const Text('Nema termina za odabrane filtere.')
        else Wrap(spacing: 16, runSpacing: 16, children: [
          _chartCard('Statusi termina', StatusChart(summary: result)),
          _chartCard('Termini po danima', WeekdayChart(summary: result)),
        ]),
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tabela statusa', style: Theme.of(context).textTheme.titleMedium),
            Table(children: [
              const TableRow(children: [Text('Status'), Text('Broj'), Text('Udio')]),
              for (final entry in result.statuses.entries)
                TableRow(children: [Text(entry.key), Text('${entry.value}'), Text(result.total == 0 ? '0%' : '${(entry.value * 100 / result.total).toStringAsFixed(1)}%')]),
            ]),
          ],
        ))),
      ]),
    );
  }

  Widget _chartCard(String title, Widget chart) => SizedBox(
    width: 420,
    child: Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 10),
      SizedBox(height: 220, child: chart),
    ]))),
  );
}

class StatusChart extends StatelessWidget {
  const StatusChart({super.key, required this.summary});
  final AppointmentAnalyticsSummary summary;
  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: SizedBox.expand(child: CustomPaint(painter: _PiePainter(summary.statuses.values.toList())))),
    const SizedBox(width: 12),
    Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < summary.statuses.length; i++)
        Row(children: [
          Icon(Icons.circle, size: 12, color: statusColors[i]),
          const SizedBox(width: 5),
          Text('${summary.statuses.keys.elementAt(i)}: ${summary.statuses.values.elementAt(i)}'),
        ]),
    ]),
  ]);
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.values);
  final List<int> values;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (a, b) => a + b);
    if (total == 0) return;
    final radius = math.min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * math.pi;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = statusColors[i]);
      start += sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) => true;
}

class WeekdayChart extends StatelessWidget {
  const WeekdayChart({super.key, required this.summary});
  final AppointmentAnalyticsSummary summary;
  @override
  Widget build(BuildContext context) {
    final maxValue = summary.days.reduce(math.max);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text('${summary.days[i]}'),
          const SizedBox(height: 4),
          Container(height: maxValue == 0 ? 0 : 150 * summary.days[i] / maxValue, width: 24, color: const Color(0xff2563eb)),
          const SizedBox(height: 4),
          Text(appointmentWeekdays[i]),
        ])),
    ]);
  }
}
