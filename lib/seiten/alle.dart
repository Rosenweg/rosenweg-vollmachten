// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';
import 'liste.dart';
import 'versammlungen.dart';

/// Alle Vollmachten, die das Konto sehen darf (Technik, Praesident; Ausschuss
/// und Verwaltung mit dem Recht „Vollmachten“ – ihre STWEG(s)), mit Suche und
/// Filter nach STWEG und Status; dazu „Wer vertritt wen“ je Versammlung.
class AlleSeite extends StatefulWidget {
  const AlleSeite({super.key, required this.daten});
  final VollmachtDaten daten;

  @override
  State<AlleSeite> createState() => _AlleSeiteState();
}

enum _Sicht { vollmachten, versammlungen }

class _AlleSeiteState extends State<AlleSeite> {
  _Sicht _sicht = _Sicht.vollmachten;
  String _suche = '';
  int? _stweg;
  Status? _status;

  Future<void> _verwalterEntwuerfe() async {
    final ja = await frage(
      context,
      'Entwürfe für alle Verwalter anlegen?',
      'Für jede Wohnung mit einem Verwalter in der Objektverwaltung entsteht ein Entwurf: alle Eigentümer bevollmächtigen den Verwalter. '
      'Wo es schon einen Entwurf oder eine aktive Vollmacht gibt, passiert nichts. Unterschreiben müssen die Eigentümer selbst.',
      ja: 'Anlegen',
    );
    if (!ja || !mounted) return;
    try {
      final r = await widget.daten.api.verwalterEntwuerfe();
      if (!mounted) return;
      final n = r['erstellt'] ?? r['created'] ?? r['angelegt'];
      zeigeMeldung(context, n is num ? '$n Entwürfe angelegt.' : 'Entwürfe angelegt.');
      await widget.daten.laden();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.daten;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        if (d.vollmachten == null) {
          if (d.fehler != null) return FehlerAnzeige(text: fehlerText(d.fehler!), nochmals: d.laden);
          return const LadeAnzeige(text: 'Vollmachten werden geladen …');
        }
        final stwegs = {for (final v in d.alle) if (v.stweg != null) v.stweg!}.toList()..sort();
        final gefiltert = [
          for (final v in d.alle)
            if ((_stweg == null || v.stweg == _stweg) && (_status == null || v.status == _status)) v,
        ];
        final kopf = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<_Sicht>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Sicht.vollmachten, icon: Icon(Icons.description_outlined), label: Text('Vollmachten')),
              ButtonSegment(value: _Sicht.versammlungen, icon: Icon(Icons.how_to_vote_outlined), label: Text('Wer vertritt wen')),
            ],
            selected: {_sicht},
            onSelectionChanged: (s) => setState(() => _sicht = s.first),
          ),
        );
        if (_sicht == _Sicht.versammlungen) {
          return Column(children: [kopf, Expanded(child: VersammlungenListe(daten: d))]);
        }
        return Column(children: [
          kopf,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Suchen (Name, Wohnung, Nr.)'),
                onChanged: (v) => setState(() => _suche = v),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                if (stwegs.length > 1)
                  for (final n in stwegs)
                    FilterChip(label: Text(stwegText(n)), selected: _stweg == n, onSelected: (b) => setState(() => _stweg = b ? n : null)),
                for (final s in Status.values)
                  FilterChip(label: Text(s.text), selected: _status == s, onSelected: (b) => setState(() => _status = b ? s : null)),
              ]),
            ]),
          ),
          Expanded(
            child: VollmachtenListe(
              daten: d,
              vollmachten: gefiltert,
              suche: _suche,
              leer: 'Keine Vollmacht in ${d.kopf.alle ? 'der Anlage' : 'deiner STWEG'}.',
              kopf: [
                if (d.kopf.alle)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: OutlinedButton.icon(
                        onPressed: _verwalterEntwuerfe,
                        icon: const Icon(Icons.auto_fix_high),
                        label: const Text('Entwürfe für Verwalter anlegen'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]);
      },
    );
  }
}
