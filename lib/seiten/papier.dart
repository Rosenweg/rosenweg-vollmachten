// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../foto_pdf.dart';
import '../vollmachten.dart';
import 'pdf.dart';

/// Unterschriebene Vollmacht hochladen (Papierweg, Entscheid Stefan
/// 28.11.2026, V2): Die App macht aus den Fotos der Seiten ein PDF und laedt
/// es hoch – die API bleibt gleich. Statt Fotos geht auch eine fertige PDF-Datei.
///
/// Nicht auf geteilten Telefonen (dort gibt es keine Dateien). Technik und
/// Praesident koennen fuer alle Vollmachtgeber auf einmal hochladen.
class PapierSeite extends StatefulWidget {
  const PapierSeite({super.key, required this.daten, required this.v, this.fotoHolen, this.dateiHolen});
  final VollmachtDaten daten;
  final Vollmacht v;

  /// Foto aufnehmen/waehlen (Tests ersetzen die Kamera).
  final Future<DateiDaten?> Function(BuildContext context, {bool galerie})? fotoHolen;
  final Future<DateiDaten?> Function(BuildContext context)? dateiHolen;

  @override
  State<PapierSeite> createState() => _PapierSeiteState();
}

class _PapierSeiteState extends State<PapierSeite> {
  final _seiten = <DateiDaten>[];
  DateiDaten? _pdf;
  late bool _alsAdmin = widget.daten.kopf.alle && !widget.v.ichGeber;
  bool _laeuft = false;

  Future<void> _foto({bool galerie = false}) async {
    final f = await (widget.fotoHolen?.call(context, galerie: galerie) ?? fotoAufnehmen(context, ausGalerie: galerie));
    if (f == null || !mounted) return;
    setState(() {
      _pdf = null;
      _seiten.add(f);
    });
  }

  Future<void> _datei() async {
    final d = widget.dateiHolen != null
        ? await widget.dateiHolen!(context)
        : (await dateienWaehlen(context, arten: const [DateiArt.pdf], hoechstens: pdfHoechstens)).firstOrNull;
    if (d == null || !mounted) return;
    setState(() {
      _seiten.clear();
      _pdf = d;
    });
  }

  Future<void> _hochladen() async {
    setState(() => _laeuft = true);
    try {
      final DateiDaten pdf = _pdf ?? await fotosZuPdf(_seiten, name: 'vollmacht-${widget.v.nummer ?? widget.v.id}-unterschrieben.pdf');
      if (pdf.groesse > pdfHoechstens) {
        if (mounted) zeigeMeldung(context, 'Die PDF ist zu gross (${groesseText(pdf.groesse)}, höchstens ${groesseText(pdfHoechstens)}). Weniger oder kleinere Fotos nehmen.', fehler: true);
        return;
      }
      if (!mounted) return;
      await mitFortschritt<void>(context, 'Unterschriebene Vollmacht wird hochgeladen …', (f) => widget.daten.api.hochladen(widget.v.id, pdf, alsAdmin: _alsAdmin, fortschritt: f));
      if (!mounted) return;
      zeigeMeldung(context, 'Hochgeladen. ${_alsAdmin ? 'Alle Vollmachtgeber gelten als unterschrieben.' : 'Deine Unterschrift ist erfasst.'}');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bereit = _seiten.isNotEmpty || _pdf != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Unterschriebene Seiten hochladen')),
      body: RosenwegInhalt(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Abschnitt(
            titel: 'So geht es',
            symbol: Icons.format_list_numbered,
            kind: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('1. In der Vollmacht „Drucken“ wählen und ausdrucken.'),
                SizedBox(height: 4),
                Text('2. Unterschreiben (jeder Vollmachtgeber selbst).'),
                SizedBox(height: 4),
                Text('3. Jede Seite fotografieren, gut ausgeleuchtet und ganz im Bild. Die App macht daraus eine PDF.'),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          if (_pdf != null)
            Card.outlined(
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf),
                title: Text(_pdf!.name),
                subtitle: Text(groesseText(_pdf!.groesse)),
                trailing: IconButton(tooltip: 'Entfernen', icon: const Icon(Icons.close), onPressed: () => setState(() => _pdf = null)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PdfDruckSeite(titel: _pdf!.name, laden: () async => _pdf!))),
              ),
            ),
          for (final (i, s) in _seiten.indexed)
            Card.outlined(
              child: ListTile(
                leading: ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.memory(s.bytes, width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 96)),
                title: Text('Seite ${i + 1}'),
                subtitle: Text(groesseText(s.groesse)),
                trailing: IconButton(tooltip: 'Seite entfernen', icon: const Icon(Icons.close), onPressed: () => setState(() => _seiten.removeAt(i))),
              ),
            ),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (_pdf == null)
              FilledButton.tonalIcon(
                onPressed: _laeuft ? null : _foto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(_seiten.isEmpty ? (kameraFuerFotos ? 'Seite fotografieren' : 'Bild wählen') : 'Weitere Seite'),
              ),
            if (_pdf == null && kameraFuerFotos)
              OutlinedButton.icon(onPressed: _laeuft ? null : () => _foto(galerie: true), icon: const Icon(Icons.photo_library_outlined), label: const Text('Aus der Galerie')),
            if (_seiten.isEmpty)
              OutlinedButton.icon(onPressed: _laeuft ? null : _datei, icon: const Icon(Icons.upload_file), label: const Text('PDF-Datei wählen')),
          ]),
          if (widget.daten.kopf.alle) ...[
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Für alle Vollmachtgeber'),
              subtitle: const Text('Technik/Präsident: die PDF gilt als Unterschrift aller offenen Vollmachtgeber.'),
              value: _alsAdmin,
              onChanged: _laeuft ? null : (b) => setState(() => _alsAdmin = b),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: bereit && !_laeuft ? _hochladen : null,
            icon: _laeuft ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cloud_upload_outlined),
            label: Text(_pdf != null ? 'PDF hochladen' : (_seiten.length > 1 ? '${_seiten.length} Seiten als PDF hochladen' : 'Als PDF hochladen')),
          ),
          const SizedBox(height: 8),
          Text('Mit dem Hochladen erklärst du, dass die Unterschrift echt ist. Die Verwaltung kann sie prüfen.', style: t.bodySmall),
        ]),
      ),
    );
  }
}
