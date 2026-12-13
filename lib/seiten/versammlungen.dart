// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';

/// Bevorstehende Versammlungen der STWEG(s), die das Konto sieht. Antippen
/// zeigt „Wer vertritt wen“. Gezaehlt wird nicht (Entscheid Stefan 28.11.2026):
/// die App zeigt nur die Vertretungen mit der Wertquote.
class VersammlungenListe extends StatefulWidget {
  const VersammlungenListe({super.key, required this.daten});
  final VollmachtDaten daten;

  @override
  State<VersammlungenListe> createState() => _VersammlungenListeState();
}

class _VersammlungenListeState extends State<VersammlungenListe> {
  int? _stweg;
  Future<List<Versammlung>>? _laden;

  /// STWEGs, aus denen die Versammlungen kommen: die, in denen ich Vollmachten sehe
  /// (Technik/Praesident: alle, in denen es Vollmachten gibt, sonst 1–8 zur Wahl).
  List<int> get _stwegs {
    final k = widget.daten.kopf;
    final s = {...k.stwegs, for (final v in widget.daten.alle) if (v.stweg != null) v.stweg!};
    if (k.alle && s.isEmpty) return [for (var i = 1; i <= 8; i++) i];
    return s.toList()..sort();
  }

  @override
  void initState() {
    super.initState();
    final s = _stwegs;
    if (s.isNotEmpty) _waehlen(s.first);
  }

  void _waehlen(int n) {
    _stweg = n;
    _laden = widget.daten.api.versammlungen(n);
  }

  @override
  Widget build(BuildContext context) {
    final stwegs = _stwegs;
    if (stwegs.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Hinweis('Für deine STWEG gibt es noch keine Versammlung im Kalender.'));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (stwegs.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 8, children: [
            for (final n in stwegs)
              ChoiceChip(label: Text(stwegText(n)), selected: _stweg == n, onSelected: (_) => setState(() => _waehlen(n))),
          ]),
        ),
      FutureBuilder<List<Versammlung>>(
        future: _laden,
        builder: (context, s) {
          if (s.hasError) return FehlerAnzeige(text: fehlerText(s.error!), nochmals: () => setState(() => _waehlen(_stweg ?? stwegs.first)));
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(24), child: LadeAnzeige(text: 'Versammlungen werden geladen …'));
          final l = s.data!;
          if (l.isEmpty) return const Hinweis('Keine bevorstehende Versammlung im Kalender dieser STWEG.');
          return Column(children: [
            for (final v in l)
              Card.outlined(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.how_to_vote_outlined),
                  title: Text(v.titel),
                  subtitle: Text([terminText(v.start), if (v.ort != null) v.ort!].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VertretungenSeite(daten: widget.daten, versammlung: v))),
                ),
              ),
          ]);
        },
      ),
    ]);
  }
}

/// Wer vertritt wen an dieser Versammlung, mit Wertquote. Ohne Weisung und ohne
/// Stimmenzaehlung.
class VertretungenSeite extends StatefulWidget {
  const VertretungenSeite({super.key, required this.daten, required this.versammlung});
  final VollmachtDaten daten;
  final Versammlung versammlung;

  @override
  State<VertretungenSeite> createState() => _VertretungenSeiteState();
}

class _VertretungenSeiteState extends State<VertretungenSeite> {
  late Future<VertretungsListe> _laden = widget.daten.api.vertretungen(widget.versammlung.id);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.versammlung.titel)),
      body: RosenwegInhalt(
        child: FutureBuilder<VertretungsListe>(
          future: _laden,
          builder: (context, s) {
            if (s.hasError) return FehlerAnzeige(text: fehlerText(s.error!), nochmals: () => setState(() => _laden = widget.daten.api.vertretungen(widget.versammlung.id)));
            if (!s.hasData) return const LadeAnzeige(text: 'Vertretungen werden geladen …');
            final l = s.data!;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text('${terminText(widget.versammlung.start)} · ${stwegText(widget.versammlung.stweg)}', style: t.titleMedium),
              const SizedBox(height: 12),
              if (l.vertretungen.isEmpty)
                const Hinweis('Für diese Versammlung gilt noch keine Vollmacht.')
              else ...[
                Abschnitt(
                  titel: 'Vertretungen (${l.vertretungen.length})',
                  symbol: Icons.how_to_vote_outlined,
                  erklaerung: 'Gültige Vollmachten für diese Versammlung. Die App zählt keine Stimmen; die Wertquote zeigt, wie viel Anteil vertreten wird.',
                  kind: Column(children: [for (final v in l.vertretungen) _VertretungKarte(v: v)]),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('Vertretene Wertquote zusammen: ${quoteText(l.summe)}', style: t.titleSmall),
                ),
              ],
              if (l.offen.isNotEmpty) ...[
                const SizedBox(height: 16),
                Abschnitt(
                  titel: 'Noch nicht gültig (${l.offen.length})',
                  symbol: Icons.edit_note,
                  erklaerung: 'Entwürfe zu dieser Versammlung, bei denen noch Unterschriften fehlen.',
                  kind: Column(children: [
                    for (final o in l.offen)
                      ListTile(
                        title: Text('${o.vollmachtgeber.join(', ')} → ${o.bevollmaechtigter}'),
                        subtitle: Text('${o.unterschrieben} von ${o.von} unterschrieben'),
                      ),
                  ]),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}

class _VertretungKarte extends StatelessWidget {
  const _VertretungKarte({required this.v});
  final Vertretung v;

  @override
  Widget build(BuildContext context) {
    final klein = Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.swap_horiz),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v.bevollmaechtigter} vertritt ${v.vollmachtgeber.join(', ')}', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                v.wohnungen.isEmpty ? 'Wohnung nicht eindeutig' : v.wohnungen.map((w) => '${w.bezeichnung} (${w.text})').join(', '),
                style: klein,
              ),
              Text(v.bezug == 'versammlung' ? 'Nur für diese Versammlung' : 'Allgemeine Vollmacht', style: klein),
            ]),
          ),
          const SizedBox(width: 8),
          Text(quoteText(v.anteil), style: Theme.of(context).textTheme.titleMedium),
        ]),
      ),
    );
  }
}
