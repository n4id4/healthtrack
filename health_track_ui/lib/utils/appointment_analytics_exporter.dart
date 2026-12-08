import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:pdf/widgets.dart' as pw;

import 'report_exporter.dart';

class AppointmentAnalyticsSummary {
  final String department;
  final String period;
  final String weekday;
  final Map<String, int> statuses;
  final List<int> days;
  final int total;
  const AppointmentAnalyticsSummary({
    required this.department,
    required this.period,
    required this.weekday,
    required this.statuses,
    required this.days,
    required this.total,
  });
}

class AppointmentAnalyticsExporter {
  static const _days = ['Pon', 'Uto', 'Sri', 'Čet', 'Pet', 'Sub', 'Ned'];
  static const _colors = [
    Color(0xff2563eb),
    Color(0xff16a34a),
    Color(0xffe05263),
    Color(0xffa47419),
  ];

  static Future<Uint8List> chart(AppointmentAnalyticsSummary data) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(const Color(0xffffffff), ui.BlendMode.src);
    void text(String value, double x, double y, {double size = 18}) {
      final painter = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(color: const Color(0xff17212f), fontSize: size),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x, y));
    }

    text('Statusi termina', 40, 15, size: 22);
    text('Termini po danima', 490, 15, size: 22);
    if (data.total > 0) {
      var start = -math.pi / 2;
      var i = 0;
      for (final entry in data.statuses.entries) {
        final sweep = entry.value / data.total * math.pi * 2;
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(140, 180), radius: 90),
          start,
          sweep,
          true,
          Paint()..color = _colors[i],
        );
        canvas.drawRect(
          Rect.fromLTWH(250, 85 + i * 36, 16, 16),
          Paint()..color = _colors[i],
        );
        text('${entry.key}: ${entry.value}', 275, 82 + i * 36);
        start += sweep;
        i++;
      }
    } else {
      text('Nema termina.', 40, 120);
    }
    final maxValue = data.days.reduce(math.max);
    for (var i = 0; i < 7; i++) {
      final height = maxValue == 0 ? 0.0 : 210.0 * data.days[i] / maxValue;
      final x = 490.0 + 65 * i;
      canvas.drawRect(
        Rect.fromLTWH(x, 290 - height, 34, height),
        Paint()..color = _colors[0],
      );
      text('${data.days[i]}', x, 265 - height, size: 16);
      text(_days[i], x, 300, size: 16);
    }
    final image = await recorder.endRecording().toImage(1000, 340);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Nije moguće pripremiti grafikone.');
      return bytes.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static List<List<String>> _rows(AppointmentAnalyticsSummary data) => [
    for (final entry in data.statuses.entries)
      [
        entry.key,
        '${entry.value}',
        data.total == 0
            ? '0%'
            : '${(entry.value * 100 / data.total).toStringAsFixed(1)}%',
      ],
  ];

  static String _department(AppointmentAnalyticsSummary data) =>
      data.department.trim().isEmpty ? 'Nije naveden' : data.department;

  static Future<Uint8List> pdf(AppointmentAnalyticsSummary data) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
    );
    final image = await chart(data);
    final document = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    document.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'HealthTrack - statistika termina',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Odjel: ${_department(data)}'),
          pw.Text('Period: ${data.period}'),
          pw.Text('Dan: ${data.weekday}'),
          pw.Text('Ukupno termina: ${data.total}'),
          pw.SizedBox(height: 12),
          pw.Image(pw.MemoryImage(image)),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Status', 'Broj', 'Udio'],
            data: _rows(data),
          ),
        ],
      ),
    );
    return document.save();
  }

  static String _escape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  static String _paragraph(String value) =>
      '<w:p><w:r><w:t xml:space="preserve">${_escape(value)}</w:t></w:r></w:p>';
  static String _cell(String value) => '<w:tc>${_paragraph(value)}</w:tc>';

  static Future<Uint8List> docx(AppointmentAnalyticsSummary data) async {
    final image = await chart(data);
    final body = StringBuffer()
      ..write(_paragraph('HealthTrack - statistika termina'))
      ..write(_paragraph('Odjel: ${_department(data)}'))
      ..write(_paragraph('Period: ${data.period}'))
      ..write(_paragraph('Dan: ${data.weekday}'))
      ..write(_paragraph('Ukupno termina: ${data.total}'))
      ..write(
        '<w:p><w:r><w:drawing><wp:inline><wp:extent cx="5760000" cy="1958400"/>'
        '<wp:docPr id="1" name="Grafikoni"/>'
        '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
        '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:nvPicPr><pic:cNvPr id="1" name="chart.png"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="chart"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="5760000" cy="1958400"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
        '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>',
      )
      ..write(
        '<w:tbl><w:tr>${['Status', 'Broj', 'Udio'].map(_cell).join()}</w:tr>',
      );
    for (final row in _rows(data)) {
      body.write('<w:tr>${row.map(_cell).join()}</w:tr>');
    }
    body.write('</w:tbl>');
    final document =
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">'
        '<w:body>$body<w:sectPr/></w:body></w:document>';
    final archive = Archive();
    void add(String name, List<int> bytes) =>
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
    add(
      '[Content_Types].xml',
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>',
      ),
    );
    add(
      '_rels/.rels',
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="root" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>',
      ),
    );
    add('word/document.xml', utf8.encode(document));
    add(
      'word/_rels/document.xml.rels',
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="chart" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/chart.png"/>'
        '</Relationships>',
      ),
    );
    add('word/media/chart.png', image);
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<String> save(
    Uint8List bytes,
    String extension,
  ) => ReportExporter.save(
    bytes,
    'Statistika_termina_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.$extension',
  );
}
