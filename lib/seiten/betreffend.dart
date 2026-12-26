// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import 'liste.dart';

/// Vollmachten, die mich betreffen: ich bin bevollmaechtigt – ueber meine
/// E-Mail, als Person oder als Mitglied der Verwaltungsfirma. Mieter sehen
/// nur diesen Bereich.
class BetreffendSeite extends StatelessWidget {
  const BetreffendSeite({super.key, required this.daten});
  final VollmachtDaten daten;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: daten,
        builder: (context, _) {
          if (daten.vollmachten == null) {
            if (daten.fehler != null) return FehlerAnzeige(text: fehlerText(daten.fehler!), nochmals: daten.laden);
            return const LadeAnzeige(text: 'Vollmachten werden geladen …');
          }
          return VollmachtenListe(
            daten: daten,
            vollmachten: daten.betreffend,
            leer: 'Niemand hat Sie bevollmächtigt. Sobald Ihnen jemand eine Vollmacht erteilt, steht sie hier.',
          );
        },
      );
}
