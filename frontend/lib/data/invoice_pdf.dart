import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// One part of the invoice as a picture, [width] × [height] in app pixels.
class InvoicePart {
  const InvoicePart(
    this.image, {
    required this.width,
    required this.height,
    required this.gap,
    required this.divider,
  });

  final pw.ImageProvider image;
  final double width;
  final double height;

  /// Space above it, with a line in the middle when [divider] is set.
  final double gap;
  final bool divider;

  /// Takes the picture of a part on the screen. The PDF is made of pictures
  /// because the pdf package cannot join Khmer letters correctly.
  static Future<InvoicePart> capture(
    RenderRepaintBoundary box, {
    required double gap,
    required bool divider,
  }) async {
    final image = await box.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return InvoicePart(
        pw.RawImage(
          bytes: data!.buffer.asUint8List(),
          width: image.width,
          height: image.height,
        ),
        width: box.size.width,
        height: box.size.height,
        gap: gap,
        divider: divider,
      );
    } finally {
      image.dispose();
    }
  }
}

/// A4 pages with the invoice [parts], never cutting one in half. A long
/// invoice is made a little smaller to fit one page before it uses a second.
Future<Uint8List> buildInvoicePdf(
  List<InvoicePart> parts, {
  required String title,
}) {
  const page = PdfPageFormat.a4;
  const side = 48.0, top = 36.0;
  final roomWide = page.width - side * 2, roomHigh = page.height - top * 2;
  final width = parts.map((p) => p.width).reduce(math.max);
  final height = parts.fold(0.0, (sum, p) => sum + p.gap + p.height);
  final largest = math.min(1.1, roomWide / width);
  final scale = (roomHigh / height).clamp(largest * 0.72, largest);

  final pages = <List<InvoicePart>>[[]];
  var used = 0.0;
  for (final part in parts) {
    final needs = (part.gap + part.height) * scale;
    if (pages.last.isNotEmpty && used + needs > roomHigh) {
      pages.add([]);
      used = 0;
    }
    pages.last.add(part);
    used += needs;
  }

  final doc = pw.Document(title: title, creator: 'FarmYerng');
  for (final list in pages) {
    doc.addPage(
      pw.Page(
        pageFormat: page,
        margin: const pw.EdgeInsets.symmetric(horizontal: side, vertical: top),
        build: (_) => pw.Align(
          alignment: pw.Alignment.topCenter,
          child: pw.SizedBox(
            width: width * scale,
            child: pw.Column(
              children: [
                for (final (i, part) in list.indexed) ...[
                  if (i > 0)
                    pw.Container(
                      height: part.gap * scale,
                      alignment: pw.Alignment.center,
                      child: part.divider
                          ? pw.Container(
                              height: 0.75,
                              margin: pw.EdgeInsets.symmetric(
                                horizontal: 16 * scale,
                              ),
                              color: PdfColors.grey300,
                            )
                          : null,
                    ),
                  pw.Image(
                    part.image,
                    width: part.width * scale,
                    height: math.min(part.height * scale, roomHigh),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
  return doc.save();
}

/// The phone's own save, print and share screens; tests replace them.
abstract final class InvoiceFiles {
  /// False when the customer closed it without saving.
  static Future<bool> Function(Uint8List pdf, String name) save =
      (pdf, name) async =>
          await FilePicker.saveFile(
            fileName: name,
            bytes: pdf,
            mimeType: 'application/pdf',
          ) !=
          null;

  static Future<bool> Function(Uint8List pdf, String name) print =
      (pdf, name) => Printing.layoutPdf(
        name: name,
        format: PdfPageFormat.a4,
        onLayout: (_) => pdf,
      );

  static Future<bool> Function(Uint8List pdf, String name, ui.Rect? from)
  share = (pdf, name, from) =>
      Printing.sharePdf(bytes: pdf, filename: name, bounds: from);
}
