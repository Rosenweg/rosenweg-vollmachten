// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/painting.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Angaben der App fuer rosenweg_basis.
///
/// kennung = applicationId (Android) = Bundle-ID (iOS/macOS) = GTK-ID (Linux)
/// = Schema des Ruecksprungs (ch.rosenweg4303.vollmachten:/anmeldung, in Authentik
/// bei rosenweg-apps eintragen) = Paket im App-Katalog (/apps, Updater).
const appAngaben = RosenwegApp(
  kennung: 'ch.rosenweg4303.vollmachten',
  name: 'Rosenweg Vollmachten',
  ordner: 'rosenweg-vollmachten',
  beschreibung: 'Vollmachten für die Versammlung: erteilen, digital signieren oder als Foto-PDF hochladen, ansehen und drucken; Verwaltung und Ausschuss sehen, wer wen vertritt.',
  quelle: 'https://github.com/Rosenweg/rosenweg-vollmachten',
  logo: AssetImage('assets/logo/rosenweg-vollmachten-512.png'),
  // Farbe des Anmeldeschirms wie der Logo-Grund (assets/logo/erzeugen.sh GRUPPE);
  // neue-app.sh setzt sie aus werkzeug/logo/flutter-apps.txt
  gruppe: RosenwegGruppe.bewohner,
  // Farbe nach der freigeschalteten Funktion (rosenweg_basis docs/gruppenfarbe.md):
  // rot Eigentuemer, Mieter, Bevollmaechtigte (eigene Vollmachten); blau Ausschuss
  // und Verwaltung mit dem Seitenrecht „vollmachten“ (mindestens lesen: sie sehen
  // die Vollmachten ihrer STWEG); gruen Technik und Praesident (alle STWEGs).
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
  farbRechte: {'vollmachten'},
);

/// --dart-define=RW_ATTRAPPE=1: ohne Anmeldung und ohne Server, mit
/// erfundenen Vorfuehrdaten (Entwicklung, Bildschirmfotos, Tests).
const attrappe = bool.fromEnvironment('RW_ATTRAPPE');
