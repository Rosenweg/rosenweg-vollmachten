// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'vollmachten.dart';

/// Ziele beim Antippen einer Benachrichtigung.
const zielVollmacht = 'vollmacht/';
const zielVersammlung = 'versammlung/';

/// Abfrage im Hintergrund (Entscheid Stefan 28.11.2026, Basis-Bausteine
/// [HintergrundAbfrage] und [Benachrichtigung], ohne Push-Dienst, keine Mail):
///
///  * „Bitte unterschreiben“ an Miteigentuemer (Entwurf, den jemand anderes anlegte)
///  * „Vollmacht ist aktiv“ / „widerrufen“ an die Bevollmaechtigten (auch als
///    Person oder Verwaltungsfirma) und an die Vollmachtgeber
///  * „Neue aktive Vollmacht“ an die Verwaltung der STWEG
///  * „Laeuft in n Tagen ab“ an die Vollmachtgeber (30 Tage vorher)
///  * Erinnerung an eine bevorstehende Versammlung 14 und 3 Tage vorher, wenn
///    noch keine Vollmacht gilt oder noch eine Unterschrift offen ist (je
///    Versammlung und Frist einmal; auch beim allerersten Abruf)
///
/// Beim ersten Mal still (nur merken), ausser den Versammlungs-Erinnerungen.
/// Android etwa alle 15 Minuten, iOS wann das System will, am Computer alle
/// 15 Minuten, solange die App laeuft; nie auf geteilten Telefonen (Basis).
///
/// Was nicht mehr gilt, verschwindet still aus den Benachrichtigungen
/// ([AktiveMeldungen]; Entscheid Stefan 27.12.2026). Unterschrieben,
/// widerrufen, geloescht oder vertreten = die passende Meldung ist weg.
Future<void> vollmachtenAbfrage(HintergrundKontext k) async {
  final n = await VollmachtApi(k.sitzung.api).neuigkeiten();

  Future<void> melden(String schluessel, List<Meldung> liste, String Function(Meldung) stand, String titel, String Function(Meldung) text, String kanal) async {
    final meldungen = k.meldungen(schluessel);
    await meldungen.abgleichen([for (final m in liste) '$schluessel-${m.id}']);
    final neu = await Neuigkeiten(k.speicher, schluessel).vergleichen({for (final m in liste) '${m.id}': stand(m)});
    for (final m in liste) {
      if (!neu.contains('${m.id}')) continue;
      await meldungen.zeigen(
        schluessel: '$schluessel-${m.id}',
        titel: titel,
        text: text(m),
        ziel: '$zielVollmacht${m.id}',
        kanal: kanal,
      );
    }
  }

  String nr(Meldung m) => m.nummer != null ? 'Nr. ${m.nummer}' : 'Vollmacht ${m.id}';

  await melden('unterschreiben', n.unterschreiben, (_) => 'offen', 'Bitte unterschreiben',
      (m) => 'Vollmacht an ${m.bevollmaechtigter ?? 'eine Person'} (${nr(m)}) wartet auf Ihre Unterschrift', 'unterschreiben');
  await melden('aktiv', n.aktiv, (_) => 'aktiv', 'Vollmacht ist aktiv', (m) => '${m.von ?? 'Eine Person'} hat Sie bevollmächtigt (${nr(m)})', 'vollmachten');
  await melden('widerrufen', n.widerrufen, (_) => 'widerrufen', 'Vollmacht widerrufen',
      (m) => 'Die Vollmacht von ${m.von ?? 'einer Person'} an ${m.bevollmaechtigter ?? 'eine Person'} wurde widerrufen (${nr(m)})', 'vollmachten');
  await melden('neu-aktiv', n.neuAktiv, (_) => 'aktiv', 'Neue aktive Vollmacht',
      (m) => '${m.von ?? 'Eine Person'} → ${m.bevollmaechtigter ?? 'eine Person'} (${nr(m)})', 'verwaltung');
  await melden('laeuft-ab', n.laeuftAb, (m) => m.gueltigBis ?? '', 'Vollmacht läuft bald ab',
      (m) => '${nr(m)} gilt noch ${m.tage ?? 0} ${m.tage == 1 ? 'Tag' : 'Tage'} (bis ${m.gueltigBis ?? '?'})', 'vollmachten');

  // Versammlung: einmal je Frist (14 und 3 Tage), auch beim ersten Abruf
  final erinnert = <String>{for (final x in (await k.speicher.lesen('erinnert') as List? ?? const [])) '$x'};
  var geaendert = false;
  final termine = k.meldungen('versammlung');
  await termine.abgleichen([
    for (final v in n.versammlungen)
      if (!v.vertreten || v.offen.isNotEmpty)
        for (final frist in const [3, 14]) 'versammlung-v${v.terminId}-$frist',
  ]);
  for (final v in n.versammlungen) {
    if (v.vertreten && v.offen.isEmpty) continue;
    for (final frist in const [3, 14]) {
      if (v.tage > frist) continue;
      final schluessel = 'v${v.terminId}-$frist';
      // bei 3 Tagen ist die 14-Tage-Meldung nicht mehr noetig
      if (frist == 14 && v.tage <= 3) {
        erinnert.add(schluessel);
        continue;
      }
      if (!erinnert.add(schluessel)) continue;
      geaendert = true;
      await termine.zeigen(
        schluessel: 'versammlung-$schluessel',
        titel: v.offen.isNotEmpty ? 'Vollmacht noch unterschreiben' : 'Versammlung in ${v.tage} ${v.tage == 1 ? 'Tag' : 'Tagen'}',
        text: v.offen.isNotEmpty
            ? '${v.titel} (${terminText(v.start)}): Ihre Unterschrift fehlt noch'
            : '${v.titel} (${terminText(v.start)}): Können Sie nicht teilnehmen? Erteilen Sie eine Vollmacht',
        ziel: v.offen.isNotEmpty ? '$zielVollmacht${v.offen.first}' : '$zielVersammlung${v.terminId}',
        kanal: 'versammlung',
      );
    }
  }
  if (geaendert) await k.speicher.schreiben('erinnert', erinnert.toList());
}
