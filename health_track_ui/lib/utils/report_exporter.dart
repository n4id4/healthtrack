import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ReportRow {
  final DateTime recordedAt;
  final double value;

  const ReportRow(this.recordedAt, this.value);
}

class ReportSeries {
  final String title;
  final int colorValue;
  final List<ReportRow> rows;

  const ReportSeries(this.title, this.colorValue, this.rows);
}

class ReportSection {
  final String title;
  final String unit;
  final List<ReportSeries> series;
  final String? error;

  const ReportSection({
    required this.title,
    required this.unit,
    required this.series,
    this.error,
  });

  int get count => series.fold(0, (sum, s) => sum + s.rows.length);
}

class ReportData {
  final String patientName;
  final String periodLabel;
  final DateTime generatedAt;
  final List<ReportSection> sections;

  const ReportData({
    required this.patientName,
    required this.periodLabel,
    required this.generatedAt,
    required this.sections,
  });
}

class ReportExporter {
  static final DateFormat _dateTime = DateFormat('dd.MM.yyyy HH:mm');
  static const double _chartWidth = 900;
  static const double _chartHeight = 380;

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _stats(ReportSection s) {
    final parts = <String>[];
    for (final series in s.series.where((x) => x.rows.isNotEmpty)) {
      final values = series.rows.map((r) => r.value).toList();
      final avg = values.reduce((a, b) => a + b) / values.length;
      final min = values.reduce(math.min);
      final max = values.reduce(math.max);
      final prefix = s.series.length > 1 ? '${series.title}: ' : '';
      parts.add(
        '${prefix}mjerenja ${values.length}, prosjek ${_num(avg)}, '
        'min ${_num(min)}, max ${_num(max)} ${s.unit}',
      );
    }
    return parts.join('\n');
  }

  static List<List<String>> _tableRows(ReportSection s) {
    final multi = s.series.length > 1;
    final rows = <({DateTime at, String title, double value})>[
      for (final series in s.series)
        for (final r in series.rows)
          (at: r.recordedAt, title: series.title, value: r.value),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return [
      for (final r in rows)
        [_dateTime.format(r.at), if (multi) r.title, _num(r.value)],
    ];
  }

  static List<String> _tableHeaders(ReportSection s) => [
    'Datum i vrijeme',
    if (s.series.length > 1) 'Serija',
    'Vrijednost (${s.unit})',
  ];

  /// Renders the trend chart for a section to PNG, or null when there is no data.
  static Future<Uint8List?> renderChart(ReportSection section) async {
    final all = section.series.expand((s) => s.rows).toList();
    if (all.isEmpty) return null;

    const scale = 2.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..scale(scale);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, _chartWidth, _chartHeight),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );

    const left = 56.0, right = 16.0, top = 16.0, bottom = 70.0;
    const chart = ui.Rect.fromLTRB(
      left,
      top,
      _chartWidth - right,
      _chartHeight - bottom,
    );

    final minValue = all.map((r) => r.value).reduce(math.min);
    final maxValue = all.map((r) => r.value).reduce(math.max);
    final spread = maxValue - minValue;
    final pad = spread == 0
        ? math.max(maxValue.abs() * 0.12, 1)
        : spread * 0.18;
    final low = minValue - pad;
    final range = (maxValue + pad) - low;

    const axisStyle = TextStyle(fontSize: 12, color: ui.Color(0xFF526173));
    final grid = ui.Paint()
      ..color = const ui.Color(0xFFE1E7EF)
      ..strokeWidth = 1;

    TextPainter label(String value) => TextPainter(
      text: TextSpan(text: value, style: axisStyle),
      textDirection: ui.TextDirection.ltr,
    )..layout();

    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(
        ui.Offset(chart.left, y),
        ui.Offset(chart.right, y),
        grid,
      );
      final tp = label((low + range * i / 4).toStringAsFixed(0));
      tp.paint(canvas, ui.Offset(chart.left - 8 - tp.width, y - tp.height / 2));
    }

    final dates = all.map((r) => r.recordedAt).toList()..sort();
    final first = dates.first;
    final last = dates.last;
    final timeRange =
        (last.millisecondsSinceEpoch - first.millisecondsSinceEpoch).toDouble();
    final dayFormat = DateFormat('dd.MM.');

    if (timeRange == 0) {
      label(
        dayFormat.format(first),
      ).paint(canvas, ui.Offset(chart.left, chart.bottom + 8));
    } else {
      for (var i = 0; i <= 4; i++) {
        final t = DateTime.fromMillisecondsSinceEpoch(
          first.millisecondsSinceEpoch + (timeRange * i / 4).round(),
        );
        final tp = label(dayFormat.format(t));
        final x = chart.left + chart.width * i / 4;
        tp.paint(canvas, ui.Offset(x - tp.width / 2, chart.bottom + 8));
      }
    }

    for (final series in section.series.where((s) => s.rows.isNotEmpty)) {
      final color = ui.Color(series.colorValue);
      final ordered = [...series.rows]
        ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
      final points = <ui.Offset>[
        for (var i = 0; i < ordered.length; i++)
          ui.Offset(
            chart.left +
                chart.width *
                    (timeRange == 0
                        ? (ordered.length <= 1 ? 0.5 : i / (ordered.length - 1))
                        : (ordered[i].recordedAt.millisecondsSinceEpoch -
                                  first.millisecondsSinceEpoch) /
                              timeRange),
            chart.bottom - chart.height * (ordered[i].value - low) / range,
          ),
      ];
      if (points.length > 1) {
        final path = ui.Path()..moveTo(points.first.dx, points.first.dy);
        for (final p in points.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(
          path,
          ui.Paint()
            ..color = color
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeJoin = ui.StrokeJoin.round,
        );
      }
      for (final p in points) {
        canvas.drawCircle(p, 4, ui.Paint()..color = color);
        canvas.drawCircle(p, 2, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
      }
    }

    var legendX = chart.left;
    const legendY = _chartHeight - 22;
    for (final series in section.series.where((s) => s.rows.isNotEmpty)) {
      canvas.drawCircle(
        ui.Offset(legendX + 5, legendY),
        5,
        ui.Paint()..color = ui.Color(series.colorValue),
      );
      final tp = label('${series.title} (${section.unit})');
      tp.paint(canvas, ui.Offset(legendX + 16, legendY - tp.height / 2));
      legendX += tp.width + 40;
    }

    final image = await recorder.endRecording().toImage(
      (_chartWidth * scale).round(),
      (_chartHeight * scale).round(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  static Future<Uint8List> buildPdf(ReportData data) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
    );
    final charts = [for (final s in data.sections) await renderChart(s)];
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'HealthTrack - Izvještaj o zdravstvenim parametrima',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Pacijent: ${data.patientName}'),
          pw.Text('Period: ${data.periodLabel}'),
          pw.Text('Generisano: ${_dateTime.format(data.generatedAt)}'),
          pw.SizedBox(height: 16),
          for (var i = 0; i < data.sections.length; i++) ...[
            pw.Text(
              '${data.sections[i].title} (${data.sections[i].unit})',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            if (data.sections[i].error != null)
              pw.Text('Greška: ${data.sections[i].error}')
            else if (data.sections[i].count == 0)
              pw.Text('Nema mjerenja za odabrani period.')
            else ...[
              pw.Text(_stats(data.sections[i])),
              pw.SizedBox(height: 6),
              if (charts[i] != null)
                pw.Image(pw.MemoryImage(charts[i]!), width: 500),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: _tableHeaders(data.sections[i]),
                data: _tableRows(data.sections[i]),
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey300,
                ),
                cellAlignment: pw.Alignment.centerLeft,
              ),
            ],
            pw.SizedBox(height: 18),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  static String _p(String text, {bool bold = false, int size = 22}) {
    final runs = text
        .split('\n')
        .map(
          (line) =>
              '<w:r><w:rPr>${bold ? '<w:b/>' : ''}<w:sz w:val="$size"/></w:rPr>'
              '<w:t xml:space="preserve">${_esc(line)}</w:t></w:r>',
        )
        .join('<w:r><w:br/></w:r>');
    return '<w:p>$runs</w:p>';
  }

  static String _cell(String text, int width, {bool bold = false}) =>
      '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/></w:tcPr>'
      '${_p(text, bold: bold, size: 20)}</w:tc>';

  static String _table(ReportSection s) {
    final headers = _tableHeaders(s);
    final width = 9600 ~/ headers.length;
    final b = StringBuffer(
      '<w:tbl><w:tblPr><w:tblBorders>'
      '<w:top w:val="single" w:sz="4"/><w:left w:val="single" w:sz="4"/>'
      '<w:bottom w:val="single" w:sz="4"/><w:right w:val="single" w:sz="4"/>'
      '<w:insideH w:val="single" w:sz="4"/><w:insideV w:val="single" w:sz="4"/>'
      '</w:tblBorders></w:tblPr>',
    );
    b.write(
      '<w:tr>${headers.map((h) => _cell(h, width, bold: true)).join()}</w:tr>',
    );
    for (final row in _tableRows(s)) {
      b.write('<w:tr>${row.map((c) => _cell(c, width)).join()}</w:tr>');
    }
    b.write('</w:tbl>');
    return b.toString();
  }

  static String _image(int n) {
    const cx = 5760000;
    final cy = (cx * _chartHeight / _chartWidth).round();
    return '<w:p><w:r><w:drawing>'
        '<wp:inline distT="0" distB="0" distL="0" distR="0">'
        '<wp:extent cx="$cx" cy="$cy"/>'
        '<wp:docPr id="$n" name="Graf $n"/>'
        '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
        '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:nvPicPr><pic:cNvPr id="$n" name="chart$n.png"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="rIdChart$n"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
        '</pic:pic></a:graphicData></a:graphic></wp:inline>'
        '</w:drawing></w:r></w:p>';
  }

  static Future<Uint8List> buildDocx(ReportData data) async {
    final charts = [for (final s in data.sections) await renderChart(s)];

    final body = StringBuffer()
      ..write(
        _p(
          'HealthTrack - Izvještaj o zdravstvenim parametrima',
          bold: true,
          size: 36,
        ),
      )
      ..write(_p('Pacijent: ${data.patientName}'))
      ..write(_p('Period: ${data.periodLabel}'))
      ..write(_p('Generisano: ${_dateTime.format(data.generatedAt)}'));

    final relationships = StringBuffer();
    final media = <String, Uint8List>{};

    for (var i = 0; i < data.sections.length; i++) {
      final s = data.sections[i];
      body.write(_p('${s.title} (${s.unit})', bold: true, size: 28));
      if (s.error != null) {
        body.write(_p('Greška: ${s.error}'));
      } else if (s.count == 0) {
        body.write(_p('Nema mjerenja za odabrani period.'));
      } else {
        body.write(_p(_stats(s)));
        final chart = charts[i];
        if (chart != null) {
          final n = i + 1;
          media['word/media/chart$n.png'] = chart;
          relationships.write(
            '<Relationship Id="rIdChart$n" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/chart$n.png"/>',
          );
          body.write(_image(n));
        }
        body.write(_table(s));
      }
      body.write('<w:p/>');
    }

    final document =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">'
        '<w:body>$body<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/>'
        '</w:sectPr></w:body></w:document>';

    const contentTypes =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>';

    const rels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>';

    final documentRels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '$relationships</Relationships>';

    final archive = Archive();
    void add(String name, List<int> bytes) =>
        archive.addFile(ArchiveFile(name, bytes.length, bytes));

    add('[Content_Types].xml', utf8.encode(contentTypes));
    add('_rels/.rels', utf8.encode(rels));
    add('word/document.xml', utf8.encode(document));
    add('word/_rels/document.xml.rels', utf8.encode(documentRels));
    media.forEach(add);

    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<String> save(Uint8List bytes, String fileName) async {
    Directory? dir;
    try {
      dir = await getDownloadsDirectory();
    } catch (_) {}
    dir ??= await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
