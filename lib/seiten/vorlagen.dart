// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';

/// Textvorlagen fuer den Umfang einer Vollmacht, je STWEG (Entscheid Stefan
/// 28.11.2026). Global (fuer alle STWEGs) pflegen nur Technik und Praesident;
/// der Ausschuss die Vorlagen seiner STWEG. Ansehen koennen alle, die sie
/// beim Erfassen brauchen.
class VorlagenSeite extends StatefulWidget {
  const VorlagenSeite({super.key, required this.daten});
  final VollmachtDaten daten;

  @override
  State<VorlagenSeite> createState() => _VorlagenSeiteState();
}

class _VorlagenSeiteState extends State<VorlagenSeite> {
  late Future<List<Vorlage>> _laden = widget.daten.api.vorlagen();

  void _neuLaden() => setState(() => _laden = widget.daten.api.vorlagen());

  Future<void> _bearbeiten([Vorlage? v]) async {
    final k = widget.daten.kopf;
    final titel = TextEditingController(text: v?.titel);
    final umfang = TextEditingController(text: v?.geltungsbereich);
    var art = v?.art ?? 'generell';
    // STWEG: Technik/Praesident auch „alle“; der Ausschuss nur seine STWEG(s)
    final moegliche = <int?>[if (k.alle) null, ...(k.alle ? [for (var i = 1; i <= 8; i++) i] : k.stwegs)];
    var stweg = v != null ? v.stweg : (moegliche.isEmpty ? null : moegliche.first);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(v == null ? 'Neue Vorlage' : 'Vorlage bearbeiten'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: titel, decoration: const InputDecoration(labelText: 'Titel *')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: art,
                decoration: const InputDecoration(labelText: 'Art'),
                items: [for (final e in artenText.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (x) => set(() => art = x ?? art),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: stweg,
                decoration: const InputDecoration(labelText: 'Gilt für'),
                items: [for (final n in moegliche) DropdownMenuItem(value: n, child: Text(n == null ? 'alle STWEGs' : stwegText(n)))],
                onChanged: v == null || k.alle ? (x) => set(() => stweg = x) : null,
              ),
              const SizedBox(height: 8),
              TextField(controller: umfang, minLines: 4, maxLines: 10, decoration: const InputDecoration(labelText: 'Umfang (Text der Vollmacht) *')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Speichern')),
          ],
        ),
      ),
    );
    final t = titel.text.trim();
    final u = umfang.text.trim();
    titel.dispose();
    umfang.dispose();
    if (ok != true || !mounted) return;
    if (t.isEmpty || u.isEmpty) {
      zeigeMeldung(context, 'Titel und Umfang müssen ausgefüllt sein.', fehler: true);
      return;
    }
    try {
      await widget.daten.api.vorlageSpeichern(v?.id, titel: t, art: art, geltungsbereich: u, stweg: stweg);
      _neuLaden();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _loeschen(Vorlage v) async {
    if (!await loeschenBestaetigen(context, 'Vorlage «${v.titel}»')) return;
    try {
      await widget.daten.api.vorlageLoeschen(v.id);
      _neuLaden();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _bearbeiten(), icon: const Icon(Icons.add), label: const Text('Neue Vorlage')),
        body: FutureBuilder<List<Vorlage>>(
          future: _laden,
          builder: (context, s) {
            if (s.hasError) return FehlerAnzeige(text: fehlerText(s.error!), nochmals: _neuLaden);
            if (!s.hasData) return const LadeAnzeige(text: 'Vorlagen werden geladen …');
            final l = s.data!;
            return RefreshIndicator(
              onRefresh: () async => _neuLaden(),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 88), children: [
                const Hinweis('Vorlagen sind Textbausteine für den Umfang einer Vollmacht. Beim Erfassen wählt man eine aus und passt sie an.'),
                const SizedBox(height: 12),
                if (l.isEmpty) const Hinweis('Noch keine Vorlage.'),
                for (final v in l)
                  Card.outlined(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      isThreeLine: true,
                      title: Text(v.titel),
                      subtitle: Text('${artenText[v.art] ?? v.art} · ${v.stweg == null ? 'alle STWEGs' : stwegText(v.stweg)}\n${v.geltungsbereich}', maxLines: 3, overflow: TextOverflow.ellipsis),
                      trailing: v.darfBearbeiten
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(tooltip: 'Bearbeiten', icon: const Icon(Icons.edit_outlined), onPressed: () => _bearbeiten(v)),
                              IconButton(tooltip: 'Löschen', icon: const Icon(Icons.delete_outline), onPressed: () => _loeschen(v)),
                            ])
                          : null,
                    ),
                  ),
              ]),
            );
          },
        ),
      );
}
