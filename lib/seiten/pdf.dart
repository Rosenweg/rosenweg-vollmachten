// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// PDF als ganze Seite, wie `pdfOeffnen` der Basis, dazu **Drucken** ueber den
/// Systemdialog (Entscheid Stefan 28.11.2026; an den Stationen direkt auf den
/// Hausdrucker) – ausdrucken, unterschreiben und als Foto wieder hochladen.
Future<void> pdfMitDrucken(BuildContext context, {required String titel, required Future<DateiDaten> Function() laden}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PdfDruckSeite(titel: titel, laden: laden)));

/// Drucken: Systemdialog (Android, iOS, macOS, Windows, Linux/GTK).
Future<void> pdfDrucken(BuildContext context, DateiDaten d) async {
  try {
    final ok = await Printing.layoutPdf(onLayout: (_) async => d.bytes, name: d.name);
    if (!ok && context.mounted) zeigeMeldung(context, 'Nicht gedruckt.');
  } catch (e) {
    Protokoll.schreiben('Drucken', e);
    if (context.mounted) zeigeMeldung(context, 'Drucken ging nicht: $e', fehler: true);
  }
}

class PdfDruckSeite extends StatefulWidget {
  const PdfDruckSeite({super.key, required this.titel, required this.laden});
  final String titel;
  final Future<DateiDaten> Function() laden;

  @override
  State<PdfDruckSeite> createState() => _PdfDruckSeiteState();
}

class _PdfDruckSeiteState extends State<PdfDruckSeite> {
  final _ansicht = GlobalKey<PdfAnsichtState>();
  DateiDaten? _datei;

  @override
  Widget build(BuildContext context) {
    final d = _datei;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titel),
        actions: [
          if (d != null) ...[
            IconButton(tooltip: 'Verkleinern', onPressed: () => _ansicht.currentState?.verkleinern(), icon: const Icon(Icons.zoom_out)),
            IconButton(tooltip: 'Vergrössern', onPressed: () => _ansicht.currentState?.vergroessern(), icon: const Icon(Icons.zoom_in)),
            IconButton(tooltip: 'Drucken', onPressed: () => pdfDrucken(context, d), icon: const Icon(Icons.print)),
            Builder(builder: (c) => IconButton(tooltip: 'Speichern', onPressed: () => dateiSpeichern(c, d), icon: const Icon(Icons.download))),
            Builder(builder: (c) => IconButton(tooltip: 'Teilen', onPressed: () => dateiTeilen(c, d), icon: const Icon(Icons.share))),
          ],
        ],
      ),
      body: PdfAnsicht(key: _ansicht, laden: widget.laden, geladen: (d) => setState(() => _datei = d)),
    );
  }
}
