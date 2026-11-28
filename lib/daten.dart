// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'vollmachten.dart';

/// Laedt ein PDF (mit dem Token der Anmeldung; in der Attrappe erfunden).
/// [geber]: die hochgeladene, unterschriebene Seite dieses Vollmachtgebers (Zeilen-Nr.).
typedef PdfLaden = Future<DateiDaten> Function(Vollmacht v, {int? geber});

/// Gemeinsamer Stand der App: die Vollmachten, die das Konto sehen darf, und
/// was es damit darf (Kopf). Wer was sieht und darf, sagt der Server.
class VollmachtDaten extends ChangeNotifier {
  VollmachtDaten(this.sitzung, {PdfLaden? pdf, Upload? upload})
      : api = VollmachtApi(sitzung.api, sitzung.dateien, upload),
        _pdf = pdf; // ignore: prefer_initializing_formals

  final RosenwegSitzung sitzung;
  final VollmachtApi api;
  final PdfLaden? _pdf;

  Kopf kopf = Kopf();
  List<Vollmacht>? vollmachten;
  Object? fehler;
  bool laedt = false;

  /// Geteiltes Telefon: ansehen und mit Karte/QR signieren (Dateien gibt es dort nicht).
  bool get geteilt => sitzung.geteiltesTelefon;

  /// Meine erteilten Vollmachten (ich bin Vollmachtgeber).
  List<Vollmacht> get erteilt => [for (final v in vollmachten ?? const <Vollmacht>[]) if (v.ichGeber) v];

  /// Vollmachten, die mich betreffen (ich bin bevollmaechtigt – auch als Person oder Verwaltungsfirma).
  List<Vollmacht> get betreffend => [for (final v in vollmachten ?? const <Vollmacht>[]) if (v.ichBevollmaechtigter && !v.ichGeber) v];

  /// Alle, die ich sehe (Technik, Praesident, Ausschuss, Verwaltung mit Recht).
  List<Vollmacht> get alle => vollmachten ?? const [];

  /// Mit „Mich betreffend“ als Einstieg beginnen, wenn ich nichts erteilen kann
  /// (Mieter, Bevollmaechtigte).
  bool get nurBetreffend => !kopf.erteilen && !kopf.sichtAufAndere;

  /// Offene Unterschriften von mir (Hinweis am Reiter).
  int get zuUnterschreiben => erteilt.where((v) => v.status == Status.entwurf && !v.ichUnterschrieben).length;

  Future<void> laden() async {
    laedt = true;
    fehler = null;
    notifyListeners();
    try {
      final (k, liste) = await api.liste();
      kopf = k;
      vollmachten = liste;
    } catch (e) {
      fehler = e;
      Protokoll.schreiben('Vollmachten laden', e);
    } finally {
      laedt = false;
      notifyListeners();
    }
  }

  Vollmacht? vollmacht(int id) => vollmachten?.where((v) => v.id == id).firstOrNull;

  /// Eine Vollmacht nachladen (Benachrichtigung zu einer, die noch nicht in der Liste ist).
  Future<Vollmacht?> einzelne(int id) async {
    final v = vollmacht(id);
    if (v != null) return v;
    await laden();
    return vollmacht(id);
  }

  Future<DateiDaten> pdf(Vollmacht v, {int? geber}) {
    final eigen = _pdf;
    if (eigen != null) return eigen(v, geber: geber);
    return sitzung.dateien.herunterladen(
      geber == null ? VollmachtApi.pdfPfad(v.id) : '${VollmachtApi.pdfPfad(v.id)}?geber=$geber',
      name: 'vollmacht-${v.nummer ?? v.id}${geber == null ? '' : '-unterschrieben'}.pdf',
    );
  }
}
