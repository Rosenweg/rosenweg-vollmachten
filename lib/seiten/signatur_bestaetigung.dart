// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';

/// Womit die Person eine digitale Signatur bestaetigt.
enum SignaturWeg {
  /// Rosenweg-Konto, frische Anmeldung ([mitBestaetigung] der Basis).
  konto,

  /// Rosenweg-Karte erneut ans Telefon halten.
  karte,

  /// Anmelde-QR aus dem Rosenweg-Konto scannen (Portal /smartphones).
  qr,
}

/// Signieren mit Karte oder QR (Entscheid Stefan 28.11.2026, "Beide freigeben"):
/// Wer mit der Karte, einem QR, vom Handy oder am geteilten Telefon angemeldet
/// ist, bestaetigt direkt vor dem Signieren noch einmal – mit der eigenen Karte
/// oder einem Anmelde-QR, den das Rosenweg-Konto ausgestellt hat. Der Server
/// (POST /api/vollmachten/:id/sign-bestaetigung) gibt dafuer einen Nachweis aus,
/// der 2 Minuten und nur fuer diese Vollmacht gilt; sign-digital verbraucht ihn.
class SignaturBestaetigung {
  /// Fuer Tests: statt des Kartenlesers bzw. der Kamera (null = echt).
  @visibleForTesting
  static Future<String?> Function(BuildContext context)? karteErsatz;
  @visibleForTesting
  static Future<String?> Function(BuildContext context)? qrErsatz;

  /// Kommt die Anmeldung mit der Karte (dann reicht das Konto nicht ohne Weiteres)?
  static bool mitKarte(VollmachtDaten d) =>
      d.geteilt ||
      const {AnmeldeArt.karte, AnmeldeArt.qr, AnmeldeArt.handy, AnmeldeArt.geteiltesTelefon}.contains(d.sitzung.stand.art);

  /// Weg waehlen: Karte, QR und – nicht am geteilten Telefon – das Rosenweg-Konto. null = abgebrochen.
  static Future<SignaturWeg?> wegWaehlen(BuildContext context, {required bool mitKonto}) => showDialog<SignaturWeg>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Unterschrift bestätigen'),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Damit niemand an einem offenen Telefon für dich unterschreibt, bestätigst du jetzt noch einmal.'),
            ),
            SimpleDialogOption(
              key: const Key('weg-karte'),
              onPressed: () => Navigator.pop(c, SignaturWeg.karte),
              child: const ListTile(
                leading: Icon(Icons.contactless_outlined),
                title: Text('Rosenweg-Karte hinhalten'),
                subtitle: Text('Deine Karte hinten ans Telefon halten.'),
              ),
            ),
            SimpleDialogOption(
              key: const Key('weg-qr'),
              onPressed: () => Navigator.pop(c, SignaturWeg.qr),
              child: const ListTile(
                leading: Icon(Icons.qr_code_scanner),
                title: Text('Anmelde-QR scannen'),
                subtitle: Text('Im Portal mit dem Rosenweg-Konto: rosenweg4303.ch/smartphones → „App auf eigenem Handy“.'),
              ),
            ),
            if (mitKonto)
              SimpleDialogOption(
                key: const Key('weg-konto'),
                onPressed: () => Navigator.pop(c, SignaturWeg.konto),
                child: const ListTile(
                  leading: Icon(Icons.login),
                  title: Text('Mit dem Rosenweg-Konto'),
                  subtitle: Text('Kurz im Browser neu anmelden.'),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
              ),
            ),
          ],
        ),
      );

  static Future<String?> _karte(BuildContext context) => (karteErsatz ?? (c) => karteLesen(
        c,
        titel: 'Unterschrift mit der Karte bestätigen',
        hinweis: 'Deine Rosenweg-Karte hinten ans Telefon halten.',
      ))(context);

  static Future<String?> _qr(BuildContext context) => (qrErsatz ?? (c) => codeScannen(
        c,
        titel: 'Anmelde-QR scannen',
        hinweis: 'Im Portal mit dem Rosenweg-Konto unter rosenweg4303.ch/smartphones „App auf eigenem Handy“ öffnen '
            'und den Code in den Rahmen halten.',
        pruefen: (w) => w.startsWith('RWTEL1:')
            ? 'Das ist der QR für geteilte Telefone. Bitte „App auf eigenem Handy“ wählen.'
            : (w.startsWith('RWAPP1:') ? null : 'Das ist kein Rosenweg-Anmelde-QR.'),
      ))(context);

  /// Karte lesen bzw. QR scannen und beim Server den Nachweis holen.
  /// -> Nachweis (rw_sigb_…) oder null (abgebrochen bzw. Fehler schon gemeldet).
  static Future<String?> nachweisHolen(BuildContext context, VollmachtApi api, int id, SignaturWeg weg) async {
    final wert = weg == SignaturWeg.karte ? await _karte(context) : await _qr(context);
    if (wert == null || !context.mounted) return null;
    try {
      final r = await api.signaturBestaetigen(id, weg == SignaturWeg.karte ? {'methode': 'karte', 'uid': wert} : {'methode': 'qr', 'code': wert});
      final b = r['bestaetigung'];
      return b is String && b.isNotEmpty ? b : null;
    } catch (e) {
      if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
      return null;
    }
  }
}
