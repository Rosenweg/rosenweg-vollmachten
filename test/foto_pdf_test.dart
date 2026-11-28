// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_vollmachten/foto_pdf.dart';
import 'package:rosenweg_vollmachten/vollmachten.dart';

DateiDaten foto(int b, int h) {
  final i = img.Image(width: b, height: h)..clear(img.ColorRgb8(240, 240, 240));
  return DateiDaten(name: 'seite.png', bytes: Uint8List.fromList(img.encodePng(i)));
}

void main() {
  test('Fotos werden eine PDF mit einer Seite je Foto', () async {
    final pdf = await fotosZuPdf([foto(300, 400), foto(400, 300)]);
    expect(pdf.typ, 'application/pdf');
    expect(String.fromCharCodes(pdf.bytes.take(5)), '%PDF-');
    final eine = await fotosZuPdf([foto(300, 400)]);
    expect(pdf.groesse, greaterThan(eine.groesse), reason: 'zwei Seiten sind grösser als eine');
    expect(pdf.groesse, lessThan(pdfHoechstens));
  });

  test('Ein kaputtes Bild gibt einen verständlichen Fehler', () async {
    expect(() => fotosZuPdf([DateiDaten(name: 'x.jpg', bytes: Uint8List.fromList([1, 2, 3]))]), throwsA(isA<FormatException>()));
  });

  test('Vollmacht lesen: Rechte, Gültigkeit als Datum, Versammlung', () {
    final v = Vollmacht.aus({
      'id': 1, 'status': 'aktiv', 'gueltig_bis_iso': '2026-12-20', 'termin_id': 11, 'weisung': 'Ja',
      'bevollmaechtigter_name': 'X', 'darf_signieren': true, 'ich_geber': true,
      'vollmachtgeber_liste': [{'name': 'A', 'signed_at': '2026-11-01T10:00:00Z', 'signatur_typ': 'digital'}],
    });
    expect(v.gueltigBis, DateTime(2026, 12, 20));
    expect(v.laeuftBald(DateTime(2026, 12, 1)), isTrue);
    expect(v.laeuftBald(DateTime(2026, 10, 1)), isFalse);
    expect(v.darfSignieren && v.ichGeber && !v.darfLoeschen, isTrue);
    expect(v.mitVersammlung, isTrue);
    expect(v.geber.single.unterschrieben, isTrue);
  });

  test('Entwurf an die API: erster Geber, Weisung nur mit Versammlung', () {
    final e = VollmachtEntwurf(geber: [Geber(name: 'A', email: 'a@example.org')], bvName: 'B', weisung: 'Ja');
    final j = e.json;
    expect(j['vollmachtgeber_email'], 'a@example.org');
    expect(j['weisung'], '');
    expect(j['termin_id'], isNull);
  });
}
