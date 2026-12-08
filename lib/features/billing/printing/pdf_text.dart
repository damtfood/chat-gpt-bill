import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

final RegExp _tamilChars = RegExp(r'[\u0B80-\u0BFF]');

/// Latin fonts embedded in the PDF. Unlike the default Helvetica these contain
/// the rupee sign, so amounts no longer print as empty boxes.
class PdfFonts {
  PdfFonts(this.regular, this.bold);

  final pw.Font regular;
  final pw.Font bold;

  static Future<PdfFonts> load() async {
    final regular = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    return PdfFonts(pw.Font.ttf(regular), pw.Font.ttf(bold));
  }
}

/// Builds PDF text widgets.
///
/// The `pdf` package cannot shape Tamil script (vowel signs end up in the wrong
/// place), so any string containing Tamil is drawn by Flutter's own text engine
/// into a transparent image and embedded. Everything else stays real PDF text.
class PdfText {
  PdfText(this.fonts);

  final PdfFonts fonts;
  final Map<String, pw.MemoryImage> _cache = {};

  Future<pw.Widget> call(
    String text, {
    double size = 10,
    bool bold = false,
    PdfColor color = PdfColors.black,
    double? maxWidth,
  }) async {
    if (!_tamilChars.hasMatch(text)) {
      return pw.Text(
        text,
        style: pw.TextStyle(
          font: bold ? fonts.bold : fonts.regular,
          fontSize: size,
          color: color,
        ),
      );
    }
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'NotoSansTamil',
          fontFamilyFallback: const ['NotoSans', 'Nirmala UI'],
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: Color(color.toInt()),
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      textWidthBasis: TextWidthBasis.longestLine,
    )..layout(maxWidth: maxWidth ?? double.infinity);

    final width = painter.width.ceilToDouble() + 1;
    final height = painter.height.ceilToDouble() + 1;
    final key = '$text|$size|$bold|${color.toInt()}|$maxWidth';
    var image = _cache[key];
    if (image == null) {
      const scale = 4.0;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.scale(scale);
      painter.paint(canvas, ui.Offset.zero);
      final picture = recorder.endRecording();
      final raster = await picture.toImage(
        (width * scale).ceil(),
        (height * scale).ceil(),
      );
      final data = await raster.toByteData(format: ui.ImageByteFormat.png);
      painter.dispose();
      final Uint8List bytes = data!.buffer.asUint8List();
      image = pw.MemoryImage(bytes);
      _cache[key] = image;
    }
    return pw.Image(image, width: width, height: height);
  }
}
