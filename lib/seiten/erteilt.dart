// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import 'formular.dart';
import 'liste.dart';

/// Meine erteilten Vollmachten. „Neue Vollmacht“ nur, wo der Server es erlaubt
/// (Eigentuemer und Wohnungs-Verwalter, Verwaltung mit Recht, Technik,
/// Praesident – Mieter nicht).
class ErteiltSeite extends StatelessWidget {
  const ErteiltSeite({super.key, required this.daten});
  final VollmachtDaten daten;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: daten,
        builder: (context, _) {
          if (daten.vollmachten == null) {
            if (daten.fehler != null) return FehlerAnzeige(text: fehlerText(daten.fehler!), nochmals: daten.laden);
            return const LadeAnzeige(text: 'Vollmachten werden geladen …');
          }
          final offen = daten.zuUnterschreiben;
          return Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: daten.kopf.erteilen
                ? FloatingActionButton.extended(
                    onPressed: () async {
                      final neu = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => FormularSeite(daten: daten)));
                      if (neu == true) await daten.laden();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Neue Vollmacht'),
                  )
                : null,
            body: VollmachtenListe(
              daten: daten,
              vollmachten: daten.erteilt,
              mitVollgeber: false,
              leer: daten.kopf.erteilen
                  ? 'Sie haben noch keine Vollmacht erteilt. Mit „Neue Vollmacht“ legen Sie eine an – zum Beispiel für die nächste Versammlung.'
                  : 'Sie haben keine Vollmacht erteilt.',
              kopf: [
                if (daten.geteilt)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Hinweis('Am geteilten Telefon können Sie Vollmachten ansehen und digital signieren – mit Ihrer Rosenweg-Karte oder einem Anmelde-QR. PDF und Hochladen gehen an Ihrem eigenen Gerät.'),
                  ),
                if (offen > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Hinweis(
                      offen == 1 ? 'Eine Vollmacht wartet auf Ihre Unterschrift.' : '$offen Vollmachten warten auf Ihre Unterschrift.',
                      art: HinweisArt.warnung,
                    ),
                  ),
              ],
            ),
          );
        },
      );
}
