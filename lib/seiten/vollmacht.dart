// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';
import 'formular.dart';
import 'liste.dart';
import 'papier.dart';
import 'pdf.dart';
import 'signatur_bestaetigung.dart';

/// Eine Vollmacht: Angaben, Stand der Unterschriften, PDF ansehen, drucken,
/// teilen, digital signieren, unterschriebene Seiten hochladen, bearbeiten,
/// widerrufen, loeschen. Welche Knoepfe es gibt, bestimmt der Server je
/// Vollmacht (`darf_*`); die App baut die Regeln nicht nach.
class VollmachtSeite extends StatelessWidget {
  const VollmachtSeite({super.key, required this.daten, required this.id});
  final VollmachtDaten daten;
  final int id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: daten,
        builder: (context, _) {
          final v = daten.vollmacht(id);
          if (v == null) {
            return Scaffold(appBar: AppBar(), body: const FehlerAnzeige(text: 'Diese Vollmacht gibt es nicht mehr oder Sie dürfen sie nicht sehen.'));
          }
          return Scaffold(
            appBar: AppBar(title: Text(v.bevollmaechtigter)),
            body: RosenwegInhalt(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                _Kopf(v: v),
                const SizedBox(height: 12),
                if (v.status == Status.entwurf) _Stand(v: v),
                _Geber(daten: daten, v: v),
                const SizedBox(height: 12),
                _Bevollmaechtigter(v: v),
                if (v.mitVersammlung) ...[const SizedBox(height: 12), _Versammlung(v: v)],
                if (v.geltungsbereich != null) ...[
                  const SizedBox(height: 12),
                  Abschnitt(titel: 'Umfang', symbol: Icons.rule, kind: Padding(padding: const EdgeInsets.all(16), child: SelectableText(v.geltungsbereich!))),
                ],
                const SizedBox(height: 16),
                _Knoepfe(daten: daten, v: v),
              ]),
            ),
          );
        },
      );
}

Widget _zeile(BuildContext context, String a, String b) {
  final t = Theme.of(context).textTheme;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 110, child: Text(a, style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      Expanded(child: SelectableText(b)),
    ]),
  );
}

class _Kopf extends StatelessWidget {
  const _Kopf({required this.v});
  final Vollmacht v;

  @override
  Widget build(BuildContext context) {
    final (farbe, symbol) = statusLook(context, v.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(artenText[v.art] ?? v.art, style: Theme.of(context).textTheme.titleLarge)),
            Chip(avatar: Icon(symbol, size: 18, color: farbe), label: Text(v.status.text)),
          ]),
          const SizedBox(height: 8),
          _zeile(context, 'Objekt', v.objekt),
          _zeile(context, 'Gültigkeit', v.gueltigkeit),
          if (v.nummer != null) _zeile(context, 'Dokument-Nr.', v.nummer!),
          if (v.status == Status.widerrufen) ...[
            _zeile(context, 'Widerrufen', v.widerrufenAm != null ? datumText(v.widerrufenAm!) : 'ja'),
            if (v.widerrufGrund != null) _zeile(context, 'Grund', v.widerrufGrund!),
          ],
          if (v.laeuftBald(DateTime.now()))
            const Padding(padding: EdgeInsets.only(top: 8), child: Hinweis('Diese Vollmacht läuft bald ab.', art: HinweisArt.warnung)),
        ]),
      ),
    );
  }
}

/// Was bei einem Entwurf noch fehlt.
class _Stand extends StatelessWidget {
  const _Stand({required this.v});
  final Vollmacht v;

  @override
  Widget build(BuildContext context) {
    final fehlt = v.geber.length - v.unterschrieben;
    final text = v.ichUnterschrieben
        ? (fehlt > 0 ? 'Sie haben unterschrieben. Es ${fehlt == 1 ? 'fehlt noch 1 Unterschrift' : 'fehlen noch $fehlt Unterschriften'}; erst dann gilt die Vollmacht.' : 'Alle haben unterschrieben.')
        : (v.darfSignieren || v.darfHochladen
            ? 'Die Vollmacht gilt erst, wenn alle Vollmachtgeber unterschrieben haben. Sie können digital signieren oder ausdrucken, unterschreiben und als Foto hochladen.'
            : 'Die Vollmacht gilt erst, wenn alle Vollmachtgeber unterschrieben haben (${v.unterschrieben} von ${v.geber.length}).');
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Hinweis(text, art: HinweisArt.warnung));
  }
}

class _Geber extends StatelessWidget {
  const _Geber({required this.daten, required this.v});
  final VollmachtDaten daten;
  final Vollmacht v;

  @override
  Widget build(BuildContext context) {
    final klein = Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Abschnitt(
      titel: v.geber.length > 1 ? 'Vollmachtgeber (${v.geber.length})' : 'Vollmachtgeber',
      symbol: Icons.person_outline,
      kind: Column(children: [
        for (final g in v.geber)
          ListTile(
            leading: Icon(g.unterschrieben ? Icons.check_circle : Icons.radio_button_unchecked, color: g.unterschrieben ? RosenwegFarben.gut : null),
            title: Text(g.name),
            subtitle: Text(
              g.unterschrieben
                  ? [
                      g.signatur == 'papier' ? 'Auf Papier unterschrieben' : 'Digital signiert',
                      datumText(g.unterschriebenAm!),
                      if (g.bestaetigung != null) g.bestaetigung!,
                    ].join(' · ')
                  : [if (g.email != null) g.email!, 'noch nicht unterschrieben'].join(' · '),
              style: klein,
            ),
            trailing: g.hatPdf && g.id != null && !daten.geteilt
                ? IconButton(
                    tooltip: 'Unterschriebene Seiten ansehen',
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: () => pdfMitDrucken(context, titel: 'Unterschrift ${g.name}', laden: () => daten.pdf(v, geber: g.id)),
                  )
                : null,
          ),
      ]),
    );
  }
}

class _Bevollmaechtigter extends StatelessWidget {
  const _Bevollmaechtigter({required this.v});
  final Vollmacht v;

  @override
  Widget build(BuildContext context) => Abschnitt(
        titel: 'Bevollmächtigt',
        symbol: Icons.handshake_outlined,
        kind: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _zeile(context, 'Name', v.verwaltungFirma ?? v.bevollmaechtigter),
            _zeile(context, 'Typ', bvTypenText[v.bvTyp] ?? v.bvTyp),
            if (v.bvEmail != null) _zeile(context, 'E-Mail', v.bvEmail!),
            if (v.bvTelefon != null) _zeile(context, 'Telefon', v.bvTelefon!),
            if (v.bvAdresse != null) _zeile(context, 'Adresse', v.bvAdresse!),
          ]),
        ),
      );
}

class _Versammlung extends StatelessWidget {
  const _Versammlung({required this.v});
  final Vollmacht v;

  @override
  Widget build(BuildContext context) => Abschnitt(
        titel: 'Versammlung',
        symbol: Icons.how_to_vote_outlined,
        kind: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _zeile(context, 'Versammlung', v.versammlung),
            if (v.terminStart != null) _zeile(context, 'Wann', terminText(v.terminStart!)),
            _zeile(context, 'Weisung', v.weisung ?? 'keine'),
          ]),
        ),
      );
}

class _Knoepfe extends StatelessWidget {
  const _Knoepfe({required this.daten, required this.v});
  final VollmachtDaten daten;
  final Vollmacht v;

  Future<void> _tun(BuildContext context, Future<String?> Function() aktion) async {
    try {
      final meldung = await aktion();
      if (meldung != null && context.mounted) zeigeMeldung(context, meldung);
      await daten.laden();
    } on BestaetigungPerEmail catch (e) {
      if (context.mounted) await zeigeEmailBestaetigung(context, e);
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _teilen(BuildContext context) async {
    try {
      final d = await daten.pdf(v);
      if (context.mounted) await dateiTeilen(context, d, text: 'Vollmacht ${v.nummer ?? ''}'.trim());
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _drucken(BuildContext context) async {
    try {
      final d = await daten.pdf(v);
      if (context.mounted) await pdfDrucken(context, d);
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _signieren(BuildContext context) async {
    final mitKarte = SignaturBestaetigung.mitKarte(daten);
    final ja = await frage(
      context,
      'Digital signieren?',
      'Sie unterschreiben die Vollmacht an ${v.bevollmaechtigter} mit einer einfachen elektronischen Signatur (ZertES Art. 2). '
      '${mitKarte ? 'Dafür halten Sie gleich Ihre Rosenweg-Karte noch einmal ans Telefon oder scannen einen Anmelde-QR aus Ihrem Rosenweg-Konto.' : 'Dafür bestätigen Sie jetzt kurz mit Ihrem Rosenweg-Konto.'} '
      'Auf dem PDF stehen Ihr Name, Zeit und Art der Bestätigung. '
      '${v.geber.length > 1 ? 'Die anderen Vollmachtgeber unterschreiben selbst; erst dann gilt die Vollmacht.' : 'Danach gilt die Vollmacht.'}',
      ja: 'Signieren',
    );
    if (!ja || !context.mounted) return;
    // Mit der Karte: Karte erneut oder QR aus dem Konto; auf dem eigenen Geraet auch das Konto
    var weg = SignaturWeg.konto;
    if (mitKarte) {
      final w = await SignaturBestaetigung.wegWaehlen(context, mitKonto: !daten.geteilt);
      if (w == null || !context.mounted) return;
      weg = w;
    }
    String? nachweis;
    if (weg != SignaturWeg.konto) {
      nachweis = await SignaturBestaetigung.nachweisHolen(context, daten.api, v.id, weg);
      if (nachweis == null || !context.mounted) return;
    }
    await _tun(context, () async {
      final r = nachweis != null
          ? await daten.api.signieren(v.id, bestaetigung: nachweis)
          : await mitBestaetigung(context, () => daten.api.signieren(v.id));
      if (r == null) return 'Nicht unterschrieben: die Bestätigung fehlt.';
      final offen = r['signatures_remaining'];
      return r['all_signed'] == true ? 'Unterschrieben. Die Vollmacht ist jetzt aktiv.' : 'Unterschrieben. Es ${offen == 1 ? 'fehlt noch 1 Unterschrift' : 'fehlen noch ${offen ?? 'weitere'} Unterschriften'}.';
    });
  }

  Future<void> _widerrufen(BuildContext context) async {
    final grund = TextEditingController();
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Vollmacht widerrufen?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Die Vollmacht an ${v.bevollmaechtigter} gilt danach nicht mehr. Das lässt sich nicht rückgängig machen.'),
          const SizedBox(height: 12),
          TextField(controller: grund, decoration: const InputDecoration(labelText: 'Grund (freiwillig)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Widerrufen')),
        ],
      ),
    );
    final text = grund.text.trim();
    grund.dispose();
    if (ja != true || !context.mounted) return;
    await _tun(context, () async {
      await daten.api.widerrufen(v.id, text.isEmpty ? null : text);
      return 'Widerrufen.';
    });
  }

  Future<void> _loeschen(BuildContext context) async {
    if (!await loeschenBestaetigen(context, 'Vollmacht', text: 'Die Vollmacht an ${v.bevollmaechtigter} wird gelöscht. Das lässt sich nicht rückgängig machen.')) return;
    if (!context.mounted) return;
    try {
      await daten.api.loeschen(v.id);
      await daten.laden();
      if (context.mounted) {
        Navigator.of(context).pop();
        zeigeMeldung(context, 'Gelöscht.');
      }
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _papierAktivieren(BuildContext context) async {
    final ja = await frage(
      context,
      'Papier-Vollmacht aktivieren?',
      'Das unterschriebene Original liegt vor und ist geprüft. Die Vollmacht gilt danach ohne weitere digitale Unterschrift.',
      ja: 'Aktivieren',
    );
    if (!ja || !context.mounted) return;
    await _tun(context, () async {
      await daten.api.papierAktivieren(v.id);
      return 'Die Vollmacht ist aktiv.';
    });
  }

  Future<void> _ki(BuildContext context) async {
    final ja = await frage(
      context,
      'Von der KI prüfen lassen?',
      'Die unterschriebene PDF (Namen, Adressen, Unterschriften) wird an einen externen Dienst geschickt (OpenRouter, von dort an Anthropic). '
      'Das passiert nur, wenn Sie jetzt zustimmen. Die KI ersetzt nicht die Prüfung der Verwaltung.',
      ja: 'An den externen Dienst senden',
    );
    if (!ja || !context.mounted) return;
    try {
      final r = await mitFortschritt<KiErgebnis>(context, 'KI prüft die PDF …', (_) => daten.api.kiPruefen(v.id));
      if (context.mounted) await _kiErgebnis(context, r);
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _kiErgebnis(BuildContext context, KiErgebnis r) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: Icon(r.bewertung == 'ok' ? Icons.check_circle_outline : Icons.warning_amber, color: r.bewertung == 'ok' ? RosenwegFarben.gut : RosenwegFarben.warnung),
          title: Text(switch (r.bewertung) { 'ok' => 'Sieht in Ordnung aus', 'warnung' => 'Mit Vorbehalt', _ => 'Bitte genau prüfen' }),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (r.kommentar != null) Text(r.kommentar!),
              const SizedBox(height: 8),
              Text(r.hashGefunden ? '• Dokument-Nr. gefunden' : '• Dokument-Nr. nicht gefunden'),
              if (r.fehlendeNamen.isNotEmpty) Text('• Namen fehlen: ${r.fehlendeNamen.join(', ')}'),
              if (r.unterschriften != null) Text('• Unterschriften erkannt: ${r.unterschriften}'),
              for (final a in r.auffaelligkeiten) Text('• $a'),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Schliessen'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final geteilt = daten.geteilt;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (geteilt) ...[
        // Signieren geht am geteilten Telefon mit Karte oder QR (28.11.2026); Dateien gibt es dort nicht
        const SizedBox(
          width: double.infinity,
          child: Hinweis(
            'Am geteilten Telefon können Sie die Vollmacht ansehen und digital signieren (mit Ihrer Karte oder einem Anmelde-QR). '
            'PDF, Drucken und Hochladen gehen an Ihrem eigenen Gerät oder an einer Station.',
          ),
        ),
        if (v.darfSignieren)
          FilledButton.tonalIcon(onPressed: () => _signieren(context), icon: const Icon(Icons.draw), label: const Text('Digital signieren')),
      ] else ...[
        FilledButton.icon(
          onPressed: () => pdfMitDrucken(context, titel: 'Vollmacht ${v.nummer ?? ''}'.trim(), laden: () => daten.pdf(v)),
          icon: const Icon(Icons.picture_as_pdf),
          label: const Text('PDF ansehen'),
        ),
        OutlinedButton.icon(onPressed: () => _drucken(context), icon: const Icon(Icons.print), label: const Text('Drucken')),
        OutlinedButton.icon(onPressed: () => _teilen(context), icon: const Icon(Icons.share), label: const Text('Teilen')),
        if (v.darfSignieren)
          FilledButton.tonalIcon(onPressed: () => _signieren(context), icon: const Icon(Icons.draw), label: const Text('Digital signieren')),
        if (v.darfHochladen)
          FilledButton.tonalIcon(
            onPressed: () async {
              final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PapierSeite(daten: daten, v: v)));
              if (ok == true) await daten.laden();
            },
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Unterschriebene Seiten hochladen'),
          ),
        if (v.darfKi) OutlinedButton.icon(onPressed: () => _ki(context), icon: const Icon(Icons.fact_check_outlined), label: const Text('Von der KI prüfen')),
      ],
      if (v.darfBearbeiten)
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => FormularSeite(daten: daten, vorhanden: v)));
            if (ok == true) await daten.laden();
          },
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Bearbeiten'),
        ),
      if (v.darfPapierAktivieren)
        OutlinedButton.icon(onPressed: () => _papierAktivieren(context), icon: const Icon(Icons.task_alt), label: const Text('Papier aktivieren')),
      if (v.darfWiderrufen)
        OutlinedButton.icon(onPressed: () => _widerrufen(context), icon: const Icon(Icons.block), label: const Text('Widerrufen')),
      if (v.darfLoeschen)
        TextButton.icon(
          onPressed: () => _loeschen(context),
          icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
          label: Text('Löschen', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
    ]);
  }
}
