// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../abfrage.dart';
import '../daten.dart';
import '../vollmachten.dart';
import 'alle.dart';
import 'betreffend.dart';
import 'erteilt.dart';
import 'formular.dart';
import 'vollmacht.dart';
import 'vorlagen.dart';

/// Die App nach der Anmeldung. Bereiche – auf dem Handy unten, am Computer
/// links:
///
///  * Erteilt: meine Vollmachten (ich bin Vollmachtgeber), „Neue Vollmacht“
///  * Mich betreffend: ich bin bevollmaechtigt (auch als Person oder
///    Verwaltungsfirma); Mieter sehen nur diesen Bereich
///  * STWEG (Verwaltung und Ausschuss mit Recht „Vollmachten“, Technik,
///    Praesident): alle Vollmachten ihrer STWEG(s) und „Wer vertritt wen“
///    je Versammlung
///  * Vorlagen (wer sie pflegen darf): Textvorlagen je STWEG
///
/// Was jemand sieht und darf, meldet der Server (GET /api/vollmachten); die
/// Farbe der App folgt der Person (rot, blau, gruen – Basis).
///
/// Ohne Push: beim Oeffnen, bei der Rueckkehr und alle 15 Minuten laedt die
/// App neu; Android/iOS fragen zusaetzlich im Hintergrund (nie auf geteilten
/// Telefonen).
class Haupt extends StatefulWidget {
  const Haupt({super.key, required this.sitzung, this.hintergrund, this.pdf, this.upload});
  final RosenwegSitzung sitzung;

  /// Abfrage im Hintergrund beim System anmelden (main.dart); null = nicht.
  final Future<void> Function()? hintergrund;

  /// PDF laden (Attrappe, Tests); null = ueber die API.
  final PdfLaden? pdf;

  /// Hochladen (Attrappe, Tests); null = ueber den Datei-Transfer der Basis.
  final Upload? upload;

  @override
  State<Haupt> createState() => _HauptState();
}

class _HauptState extends State<Haupt> {
  late final daten = VollmachtDaten(widget.sitzung, pdf: widget.pdf, upload: widget.upload);
  StreamSubscription<String>? _abo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _benachrichtigungen());
  }

  Future<void> _benachrichtigungen() async {
    try {
      await Benachrichtigung.einrichten(widget.sitzung.app);
      _abo = Benachrichtigung.angetippt.listen(_ziel);
      final z = await Benachrichtigung.startZiel();
      if (z != null) await _ziel(z);
      if (widget.sitzung.geteiltesTelefon) return;
      await widget.hintergrund?.call();
      await Benachrichtigung.erlaubnisFragen();
    } catch (e) {
      Protokoll.schreiben('Benachrichtigungen', e);
    }
  }

  /// Ziel einer Benachrichtigung: `vollmacht/<id>` oder `versammlung/<id>`.
  Future<void> _ziel(String ziel) async {
    if (!mounted) return;
    if (ziel.startsWith(zielVollmacht)) {
      final id = int.tryParse(ziel.substring(zielVollmacht.length));
      if (id == null) return;
      final v = await daten.einzelne(id);
      if (v == null || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => VollmachtSeite(daten: daten, id: id)));
    } else if (ziel.startsWith(zielVersammlung)) {
      final id = int.tryParse(ziel.substring(zielVersammlung.length));
      if (id == null) return;
      if (daten.vollmachten == null) await daten.laden();
      if (!mounted) return;
      if (daten.kopf.erteilen) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FormularSeite(daten: daten, versammlungId: id)));
      }
    }
  }

  Future<void> _nachfragen() async {
    await daten.laden();
    // Am Computer fragt kein System im Hintergrund: solange die App laeuft
    if (!HintergrundAbfrage.vomSystem && !widget.sitzung.geteiltesTelefon) {
      await HintergrundAbfrage.einmal(widget.sitzung.app, vollmachtenAbfrage, sitzung: widget.sitzung);
    }
  }

  @override
  void dispose() {
    _abo?.cancel();
    daten.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sitzung;
    return BeimOeffnen(
      pruefen: _nachfragen,
      alle: const Duration(minutes: 15),
      child: ListenableBuilder(
        listenable: daten,
        builder: (context, _) {
          final k = daten.kopf;
          final offen = daten.zuUnterschreiben;
          // „Erteilt“ gibt es, wenn ich erteilen darf oder schon erteilt habe
          final erteilt = k.erteilen || daten.erteilt.isNotEmpty || daten.vollmachten == null;
          return RosenwegGeruest(
            titel: Text(s.app.name),
            logo: Padding(
              padding: const EdgeInsets.all(10),
              // rot alle, blau Ausschuss/Verwaltung mit Recht, gruen Technik/Praesident
              child: FarbLogo(sitzung: s, klein: true),
            ),
            aktionen: [
              IconButton(tooltip: 'Neu laden', icon: const Icon(Icons.refresh), onPressed: daten.laden),
              _Menue(sitzung: s),
            ],
            ziele: [
              if (erteilt)
                GeruestZiel(
                  titel: offen > 0 ? 'Erteilt ($offen)' : 'Erteilt',
                  symbol: Icons.edit_document,
                  gewaehltSymbol: Icons.edit_document,
                  seite: (_) => ErteiltSeite(daten: daten),
                ),
              GeruestZiel(
                titel: 'Mich betreffend',
                symbol: Icons.assignment_ind_outlined,
                gewaehltSymbol: Icons.assignment_ind,
                seite: (_) => BetreffendSeite(daten: daten),
              ),
              if (k.sichtAufAndere)
                GeruestZiel(
                  titel: k.alle ? 'Alle' : 'STWEG',
                  symbol: Icons.groups_outlined,
                  gewaehltSymbol: Icons.groups,
                  seite: (_) => AlleSeite(daten: daten),
                ),
              if (k.vorlagen)
                GeruestZiel(
                  titel: 'Vorlagen',
                  symbol: Icons.article_outlined,
                  gewaehltSymbol: Icons.article,
                  seite: (_) => VorlagenSeite(daten: daten),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Menue oben rechts: Anmeldung, Ueber, Abmelden (nicht auf geteilten
/// Telefonen – dort meldet Rosenweg Geraet ab). Abmelden meldet auch die
/// Abfrage im Hintergrund ab.
class _Menue extends StatelessWidget {
  const _Menue({required this.sitzung});
  final RosenwegSitzung sitzung;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Mehr',
        onSelected: (w) async {
          switch (w) {
            case 'anmeldung':
              await zeigeAnmeldung(context, sitzung);
            case 'ueber':
              await zeigeUeber(context, sitzung.app);
            case 'abmelden':
              if (await frage(context, 'Abmelden?', 'Danach musst du dich neu anmelden. Benachrichtigungen kommen erst wieder nach der Anmeldung.',
                  ja: 'Abmelden')) {
                await HintergrundAbfrage.abmelden(sitzung.app);
                await sitzung.abmelden();
              }
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'anmeldung', child: Text('Anmeldung: ${sitzung.name ?? 'angemeldet'}')),
          PopupMenuItem(value: 'ueber', child: Text('Über ${sitzung.app.name}')),
          if (!sitzung.geteiltesTelefon) const PopupMenuItem(value: 'abmelden', child: Text('Abmelden')),
        ],
      );
}
