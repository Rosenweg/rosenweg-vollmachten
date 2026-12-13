// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';
import 'vollmacht.dart';

/// Farbe und Symbol zum Status.
(Color, IconData) statusLook(BuildContext context, Status s) => switch (s) {
      Status.aktiv => (RosenwegFarben.gut, Icons.verified_outlined),
      Status.entwurf => (RosenwegFarben.warnung, Icons.edit_note),
      Status.abgelaufen => (Theme.of(context).colorScheme.outline, Icons.history_toggle_off),
      Status.widerrufen => (Theme.of(context).colorScheme.error, Icons.block),
    };

/// Eine Vollmacht in der Liste: Wer → wen, Objekt, Art, Gueltigkeit,
/// Versammlung; Stand der Unterschriften; antippen = Einzelheiten.
class VollmachtKarte extends StatelessWidget {
  const VollmachtKarte({super.key, required this.daten, required this.vollmacht, this.mitVollgeber = true});
  final VollmachtDaten daten;
  final Vollmacht vollmacht;

  /// Vollmachtgeber im Titel nennen (in „Mich betreffend“ ist das wichtig, in „Erteilt“ bin ich es selbst).
  final bool mitVollgeber;

  @override
  Widget build(BuildContext context) {
    final v = vollmacht;
    final (farbe, symbol) = statusLook(context, v.status);
    final t = Theme.of(context).textTheme;
    final klein = t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final geber = v.geber.map((g) => g.name).join(', ');
    final offen = v.status == Status.entwurf && v.geber.isNotEmpty;
    final stand = [
      v.status.text,
      if (offen) '${v.unterschrieben} von ${v.geber.length} unterschrieben',
      if (v.status == Status.aktiv || v.status == Status.entwurf) v.gueltigkeit,
      if (v.status == Status.widerrufen && v.widerrufenAm != null) 'am ${datumText(v.widerrufenAm!)}',
    ].join(' · ');
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VollmachtSeite(daten: daten, id: v.id))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2, right: 12), child: Icon(symbol, color: farbe)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(mitVollgeber ? '$geber → ${v.bevollmaechtigter}' : v.bevollmaechtigter, style: t.titleMedium),
                const SizedBox(height: 2),
                Text('${artenText[v.art] ?? v.art} · ${v.objekt}', style: klein),
                if (v.mitVersammlung) Text('Für: ${v.versammlung}${v.terminStart != null ? ' · ${terminText(v.terminStart!)}' : ''}', style: klein),
                const SizedBox(height: 2),
                Text(stand, style: klein?.copyWith(color: v.status == Status.entwurf || v.status == Status.widerrufen ? farbe : null, fontWeight: FontWeight.w500)),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

/// Liste in Abschnitten: Entwuerfe (wartet), Aktiv, Beendet (zum Aufklappen).
class VollmachtenListe extends StatefulWidget {
  const VollmachtenListe({super.key, required this.daten, required this.vollmachten, required this.leer, this.mitVollgeber = true, this.kopf = const [], this.suche = ''});
  final VollmachtDaten daten;
  final List<Vollmacht> vollmachten;

  /// Text, wenn nichts da ist.
  final String leer;
  final bool mitVollgeber;

  /// Oben vor den Abschnitten (Hinweise, Filter).
  final List<Widget> kopf;
  final String suche;

  @override
  State<VollmachtenListe> createState() => _VollmachtenListeState();
}

class _VollmachtenListeState extends State<VollmachtenListe> {
  bool _beendetOffen = false;

  bool _passt(Vollmacht v) {
    final q = widget.suche.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [v.titel, v.objekt, v.nummer ?? '', v.versammlung, v.geltungsbereich ?? ''].any((s) => s.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final alle = [for (final v in widget.vollmachten) if (_passt(v)) v];
    final entwuerfe = [for (final v in alle) if (v.status == Status.entwurf) v];
    final aktiv = [for (final v in alle) if (v.status == Status.aktiv) v];
    final beendet = [for (final v in alle) if (v.status == Status.abgelaufen || v.status == Status.widerrufen) v];
    Widget karten(List<Vollmacht> l) => Column(children: [for (final v in l) VollmachtKarte(daten: widget.daten, vollmacht: v, mitVollgeber: widget.mitVollgeber)]);
    return RefreshIndicator(
      onRefresh: widget.daten.laden,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          ...widget.kopf,
          if (alle.isEmpty) Hinweis(widget.vollmachten.isEmpty ? widget.leer : 'Keine Vollmacht passt zur Suche.'),
          if (entwuerfe.isNotEmpty)
            Abschnitt(titel: 'Entwürfe', symbol: Icons.edit_note, erklaerung: 'Noch nicht gültig: es fehlen Unterschriften.', kind: karten(entwuerfe)),
          if (aktiv.isNotEmpty) ...[
            if (entwuerfe.isNotEmpty) const SizedBox(height: 12),
            Abschnitt(titel: 'Aktiv', symbol: Icons.verified_outlined, kind: karten(aktiv)),
          ],
          if (beendet.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text('Abgelaufen oder widerrufen (${beendet.length})'),
                  trailing: Icon(_beendetOffen ? Icons.expand_less : Icons.expand_more),
                  onTap: () => setState(() => _beendetOffen = !_beendetOffen),
                ),
                if (_beendetOffen) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: karten(beendet)),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
