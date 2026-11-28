// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Hoechstgroesse einer hochgeladenen PDF (die API nimmt bis 20 MB).
const pdfHoechstens = 20 * 1024 * 1024;

/// Aus den Fotos der unterschriebenen Seiten eine PDF machen (Entscheid
/// Stefan 28.11.2026, V2: die App macht das PDF, die API bleibt gleich).
///
/// Jedes Foto wird eine A4-Seite (Hoch- oder Querformat nach dem Bild, mit
/// kleinem Rand), gedreht nach EXIF, als JPEG (hoechstens [maxKante] Pixel,
/// [qualitaet] 1–100). Laeuft in einem eigenen Isolate. Wirft [FormatException],
/// wenn ein Bild nicht lesbar ist.
Future<DateiDaten> fotosZuPdf(List<DateiDaten> fotos, {String name = 'vollmacht-unterschrieben.pdf', int maxKante = 2000, int qualitaet = 85}) async {
  if (fotos.isEmpty) throw ArgumentError('Mindestens ein Foto');
  final bytes = await compute(_bauen, (fotos.map((f) => f.bytes).toList(), maxKante, qualitaet));
  return DateiDaten(name: name, bytes: bytes, typ: 'application/pdf');
}

Future<Uint8List> _bauen((List<Uint8List>, int, int) a) async {
  final (rohe, maxKante, qualitaet) = a;
  final pdf = pw.Document(title: 'Unterschriebene Vollmacht', creator: 'Rosenweg Vollmachten');
  for (final roh in rohe) {
    var b = img.decodeImage(roh);
    if (b == null) throw const FormatException('Dieses Bild lässt sich nicht lesen.');
    b = img.bakeOrientation(b);
    final lang = b.width > b.height ? b.width : b.height;
    if (lang > maxKante) {
      b = b.width >= b.height ? img.copyResize(b, width: maxKante) : img.copyResize(b, height: maxKante);
    }
    final jpg = Uint8List.fromList(img.encodeJpg(b, quality: qualitaet));
    final quer = b.width > b.height;
    final format = quer ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    final bild = pw.MemoryImage(jpg);
    pdf.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(18),
      build: (_) => pw.Center(child: pw.Image(bild, fit: pw.BoxFit.contain)),
    ));
  }
  return Uint8List.fromList(await pdf.save());
}
