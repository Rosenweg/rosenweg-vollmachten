// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_vollmachten/abfrage.dart';
import 'package:rosenweg_vollmachten/app.dart';
import 'package:rosenweg_vollmachten/attrappe.dart';
import 'package:rosenweg_vollmachten/seiten/haupt.dart';
import 'package:rosenweg_vollmachten/seiten/signatur_bestaetigung.dart';

Future<void> sichtbar(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);
  setUp(() => Benachrichtigung.attrappe = []);

  Future<(Attrappe, RosenwegSitzung)> zeigen(WidgetTester t, {Size groesse = const Size(412, 860), Attrappe? attrappe}) async {
    t.view.physicalSize = groesse;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = attrappe ?? Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    s.geteiltesTelefon = a.geteiltesTelefon;
    await s.starten();
    await t.pumpWidget(RosenwegRahmen(sitzung: s, inhalt: (_) => Haupt(sitzung: s, pdf: a.pdf, upload: a.hochladen)));
    await t.pumpAndSettle();
    return (a, s);
  }

  testWidgets('Eigentümerin: erteilte Vollmachten in Abschnitten, nur ihre', (t) async {
    final (a, _) = await zeigen(t);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Erteilt (1)'), findsOneWidget, reason: 'eine Unterschrift fehlt');
    expect(find.text('Mich betreffend'), findsOneWidget);
    expect(find.text('STWEG'), findsNothing);
    expect(find.text('Vorlagen'), findsNothing);
    expect(find.text('Eine Vollmacht wartet auf Ihre Unterschrift.'), findsOneWidget);
    expect(find.text('Entwürfe'), findsOneWidget);
    await sichtbar(t, find.text('Hans Beispiel'));
    expect(find.text('Aktiv'), findsOneWidget);
    // fremde Vollmacht (Peter Probe) und die, die mich betrifft, stehen hier nicht
    expect(find.textContaining('Peter Probe'), findsNothing);
    expect(find.text('Neue Vollmacht'), findsOneWidget);
    expect(a.anfragen.any((r) => r.pfad == '/api/vollmachten'), isTrue);
  });

  testWidgets('Mieter: nur „Mich betreffend“, kein „Neue Vollmacht“', (t) async {
    await zeigen(t, attrappe: Attrappe(person: Nutzer.mieter));
    expect(find.byType(NavigationBar), findsNothing, reason: 'nur ein Bereich');
    expect(find.text('Neue Vollmacht'), findsNothing);
    expect(find.textContaining('Erteilt'), findsNothing);
    expect(find.textContaining('Peter Probe'), findsNothing);
    expect(find.textContaining('Erika Muster'), findsOneWidget, reason: 'nur die Vollmacht, die mich betrifft (Entwurf an Lea)');
  });

  testWidgets('Mich betreffend: ich bin bevollmächtigt', (t) async {
    await zeigen(t);
    await t.tap(find.text('Mich betreffend'));
    await t.pumpAndSettle();
    expect(find.textContaining('Peter Probe → Erika Muster'), findsOneWidget);
    expect(find.textContaining('Hans Beispiel'), findsNothing);
  });

  testWidgets('Signieren: mit Bestätigung, danach aktiv', (t) async {
    final (a, _) = await zeigen(t);
    await t.tap(find.textContaining('Lea Probst'));
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Digital signieren'));
    expect(find.text('Digital signieren'), findsOneWidget);
    await t.tap(find.text('Digital signieren'));
    await t.pumpAndSettle();
    expect(find.textContaining('ZertES Art. 2'), findsOneWidget);
    expect(find.textContaining('Rosenweg-Konto'), findsOneWidget);
    await t.tap(find.text('Signieren'));
    await t.pumpAndSettle();
    expect(a.anfragen.where((r) => r.methode == 'POST' && r.pfad == '/api/vollmachten/3/sign-digital'), hasLength(1));
    expect(find.textContaining('Unterschrieben. Die Vollmacht ist jetzt aktiv.'), findsOneWidget);
    expect(find.text('Digital signieren'), findsNothing);
    expect(find.textContaining('frisch angemeldet in der App', skipOffstage: false), findsWidgets, reason: 'Art der Bestätigung steht bei der Unterschrift');
  });

  testWidgets('Detail: Versammlung und Weisung, Unterschriften je Geber', (t) async {
    await zeigen(t);
    await t.tap(find.textContaining('Muster Immobilien AG'));
    await t.pumpAndSettle();
    expect(find.text('Vollmachtgeber (2)'), findsOneWidget);
    expect(find.textContaining('Sie haben unterschrieben. Es fehlt noch 1 Unterschrift'), findsOneWidget);
    await sichtbar(t, find.text('Weisung'));
    expect(find.text('Ordentliche Eigentümerversammlung 2026'), findsOneWidget);
    expect(find.textContaining('Traktandum 4'), findsOneWidget);
    // bearbeiten geht, solange niemand unterschrieben hat – hier hat Erika schon unterschrieben
    expect(find.text('Bearbeiten'), findsNothing);
    expect(find.text('Digital signieren'), findsNothing);
  });

  testWidgets('Neue Vollmacht: Wohnung, Versammlung, Weisung, Entwurf anlegen', (t) async {
    final (a, _) = await zeigen(t);
    await t.tap(find.text('Neue Vollmacht'));
    await t.pumpAndSettle();
    expect(find.text('Neue Vollmacht'), findsWidgets);
    // die einzige Wohnung ist vorgewählt, ich selbst bin erster Vollmachtgeber
    expect(find.text('Erika Muster'), findsOneWidget);
    await t.tap(find.text('Wen bevollmächtigen Sie?'));
    await t.pumpAndSettle();
    await t.tap(find.text('Externe Person (von Hand)').last);
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Name *'), 'Beat Beispiel');
    await sichtbar(t, find.text('Für diese Versammlung'));
    await t.tap(find.text('Für diese Versammlung'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Ordentliche Eigentümerversammlung 2026').last);
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Weisung (freiwillig)'));
    await t.enterText(find.widgetWithText(TextFormField, 'Weisung (freiwillig)'), 'Überall Ja');
    await t.pump();
    await sichtbar(t, find.text('Entwurf speichern'));
    await t.tap(find.text('Entwurf speichern'));
    await t.pumpAndSettle();
    final post = a.anfragen.where((r) => r.methode == 'POST' && r.pfad == '/api/vollmachten').single.koerper as Map;
    expect(post['wohnung_id'], 301);
    expect(post['bevollmaechtigter_name'], 'Beat Beispiel');
    expect(post['bevollmaechtigter_typ'], 'extern');
    expect(post['termin_id'], 11);
    expect(post['weisung'], 'Überall Ja');
    expect((post['vollmachtgeber'] as List).single['email'], Attrappe.ichEmail);
    // gleich die neue Vollmacht, dort wird unterschrieben
    await sichtbar(t, find.text('Digital signieren'));
    expect(find.text('Digital signieren'), findsOneWidget);
    expect(find.textContaining('Entwurf gespeichert'), findsOneWidget);
  });

  testWidgets('Neue Vollmacht ohne Name: der Server meldet den Fehler am Feld', (t) async {
    await zeigen(t);
    await t.tap(find.text('Neue Vollmacht'));
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Entwurf speichern'));
    await t.tap(find.text('Entwurf speichern'));
    await t.pumpAndSettle();
    expect(find.text('Bitte die markierten Felder prüfen.'), findsWidgets);
  });

  testWidgets('Ausschuss: Reiter STWEG und Vorlagen, „Wer vertritt wen“ mit Wertquote', (t) async {
    await zeigen(t, attrappe: Attrappe(person: Nutzer.ausschuss));
    expect(find.text('STWEG'), findsOneWidget);
    expect(find.text('Vorlagen'), findsOneWidget);
    await t.tap(find.text('STWEG'));
    await t.pumpAndSettle();
    await sichtbar(t, find.textContaining('Peter Probe → Muster Immobilien AG'));
    expect(find.textContaining('Peter Probe'), findsWidgets, reason: 'Vollmachten der STWEG');
    await t.tap(find.text('Wer vertritt wen'));
    await t.pumpAndSettle();
    expect(find.text('Ordentliche Eigentümerversammlung 2026'), findsOneWidget);
    await t.tap(find.text('Ordentliche Eigentümerversammlung 2026'));
    await t.pumpAndSettle();
    expect(find.textContaining('Muster Immobilien AG vertritt Peter Probe'), findsOneWidget);
    expect(find.text('9.5 %'), findsOneWidget);
    expect(find.text('11.0 %'), findsOneWidget);
    expect(find.textContaining('zusammen: 20.5 %'), findsOneWidget);
    expect(find.textContaining('Noch nicht gültig (1)'), findsOneWidget);
    // ohne Weisung, ohne Stimmenzählung
    expect(find.textContaining('Traktandum'), findsNothing);
  });

  testWidgets('Vorlagen: Ausschuss ändert nur die der eigenen STWEG', (t) async {
    await zeigen(t, attrappe: Attrappe(person: Nutzer.ausschuss));
    await t.tap(find.text('Vorlagen'));
    await t.pumpAndSettle();
    expect(find.text('Vertretung an der Versammlung'), findsOneWidget);
    expect(find.text('Nur Auskunft (STWEG 3)'), findsOneWidget);
    expect(find.byTooltip('Bearbeiten'), findsOneWidget, reason: 'die globale Vorlage nicht');
  });

  testWidgets('Verwaltung: Papier aktivieren und KI-Prüfung nur auf Knopfdruck mit Hinweis', (t) async {
    final (a, _) = await zeigen(t, attrappe: Attrappe(person: Nutzer.verwaltung));
    expect(find.text('Neue Vollmacht'), findsOneWidget);
    await t.tap(find.text('STWEG'));
    await t.pumpAndSettle();
    await sichtbar(t, find.textContaining('Peter Probe → Muster Immobilien AG'));
    await t.tap(find.textContaining('Peter Probe → Muster Immobilien AG'));
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Von der KI prüfen'));
    // nichts geht automatisch an den externen Dienst
    expect(a.anfragen.where((r) => r.pfad.endsWith('verify-ai')), isEmpty);
    await t.tap(find.text('Von der KI prüfen'));
    await t.pumpAndSettle();
    expect(find.textContaining('externen Dienst geschickt (OpenRouter'), findsOneWidget);
    await t.tap(find.text('Abbrechen').last);
    await t.pumpAndSettle();
    expect(a.anfragen.where((r) => r.pfad.endsWith('verify-ai')), isEmpty, reason: 'abgebrochen = nichts gesendet');
    await t.tap(find.text('Von der KI prüfen'));
    await t.pumpAndSettle();
    await t.tap(find.text('An den externen Dienst senden'));
    await t.pumpAndSettle();
    expect((a.anfragen.where((r) => r.pfad.endsWith('verify-ai')).single.koerper as Map)['bestaetigt_extern'], true);
    expect(find.text('Sieht in Ordnung aus'), findsOneWidget);
  });

  testWidgets('Verwaltungsfirma sieht „Mich betreffend“ (V8)', (t) async {
    await zeigen(t, attrappe: Attrappe(person: Nutzer.verwaltung));
    await t.tap(find.text('Mich betreffend'));
    await t.pumpAndSettle();
    expect(find.textContaining('Muster Immobilien AG'), findsWidgets);
  });

  testWidgets('Technik: Reiter „Alle“ mit Filter', (t) async {
    await zeigen(t, attrappe: Attrappe(person: Nutzer.technik));
    expect(find.text('Alle'), findsOneWidget);
    await t.tap(find.text('Alle'));
    await t.pumpAndSettle();
    expect(find.text('Entwürfe für Verwalter anlegen'), findsOneWidget);
    await t.tap(find.widgetWithText(FilterChip, 'Widerrufen'));
    await t.pumpAndSettle();
    expect(find.textContaining('Keine Vollmacht'), findsOneWidget);
  });

  testWidgets('Geteiltes Telefon: ansehen und signieren, kein PDF, kein Hochladen (V11)', (t) async {
    await zeigen(t, attrappe: Attrappe(geteiltesTelefon: true));
    expect(find.textContaining('Am geteilten Telefon können Sie Vollmachten ansehen und digital signieren'), findsOneWidget);
    await sichtbar(t, find.textContaining('Lea Probst'));
    await t.tap(find.textContaining('Lea Probst'));
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Digital signieren'));
    expect(find.textContaining('ansehen und digital signieren', skipOffstage: false), findsOneWidget);
    expect(find.text('Digital signieren'), findsOneWidget);
    expect(find.text('PDF ansehen'), findsNothing);
    expect(find.textContaining('hochladen'), findsNothing);
    expect(find.text('Drucken'), findsNothing);
  });

  group('Signieren mit Karte oder QR (geteiltes Telefon)', () {
    tearDown(() {
      SignaturBestaetigung.karteErsatz = null;
      SignaturBestaetigung.qrErsatz = null;
    });

    Future<Attrappe> bisZurWahl(WidgetTester t) async {
      final (a, _) = await zeigen(t, attrappe: Attrappe(geteiltesTelefon: true));
      await sichtbar(t, find.textContaining('Lea Probst'));
      await t.tap(find.textContaining('Lea Probst'));
      await t.pumpAndSettle();
      await sichtbar(t, find.text('Digital signieren'));
      await t.tap(find.text('Digital signieren'));
      await t.pumpAndSettle();
      expect(find.textContaining('Rosenweg-Karte noch einmal ans Telefon'), findsOneWidget);
      await t.tap(find.text('Signieren'));
      await t.pumpAndSettle();
      expect(find.text('Unterschrift bestätigen'), findsOneWidget);
      expect(find.byKey(const Key('weg-konto')), findsNothing, reason: 'am geteilten Telefon kein Konto-Weg');
      return a;
    }

    testWidgets('Karte erneut hinhalten: Nachweis holen, damit signieren', (t) async {
      SignaturBestaetigung.karteErsatz = (_) async => Attrappe.karteUid;
      final a = await bisZurWahl(t);
      await t.tap(find.byKey(const Key('weg-karte')));
      await t.pumpAndSettle();
      final b = a.anfragen.singleWhere((r) => r.pfad == '/api/vollmachten/3/sign-bestaetigung');
      expect(b.koerper, {'methode': 'karte', 'uid': Attrappe.karteUid});
      final s = a.anfragen.singleWhere((r) => r.pfad == '/api/vollmachten/3/sign-digital');
      expect(s.koerper, {'bestaetigung': 'rw_sigb_attrappe3'});
      expect(find.textContaining('Unterschrieben. Die Vollmacht ist jetzt aktiv.'), findsOneWidget);
      expect(find.textContaining('erneut vorgelegt', skipOffstage: false), findsWidgets);
    });

    testWidgets('Anmelde-QR aus dem Konto scannen', (t) async {
      SignaturBestaetigung.qrErsatz = (_) async => Attrappe.kontoQr;
      final a = await bisZurWahl(t);
      await t.tap(find.byKey(const Key('weg-qr')));
      await t.pumpAndSettle();
      expect(a.anfragen.singleWhere((r) => r.pfad == '/api/vollmachten/3/sign-bestaetigung').koerper,
          {'methode': 'qr', 'code': Attrappe.kontoQr});
      expect(find.textContaining('Unterschrieben.'), findsOneWidget);
    });

    testWidgets('fremde Karte: Meldung, nicht signiert', (t) async {
      SignaturBestaetigung.karteErsatz = (_) async => '0411223344556677';
      final a = await bisZurWahl(t);
      await t.tap(find.byKey(const Key('weg-karte')));
      await t.pumpAndSettle();
      expect(find.textContaining('gehört nicht zu Ihrem Konto'), findsOneWidget);
      expect(a.anfragen.where((r) => r.pfad == '/api/vollmachten/3/sign-digital'), isEmpty);
    });

    testWidgets('Karte lesen abgebrochen: nichts geschickt', (t) async {
      SignaturBestaetigung.karteErsatz = (_) async => null;
      final a = await bisZurWahl(t);
      await t.tap(find.byKey(const Key('weg-karte')));
      await t.pumpAndSettle();
      expect(a.anfragen.where((r) => r.pfad.contains('/sign-')), isEmpty);
    });
  });

  testWidgets('Desktop (Station): Leiste links', (t) async {
    await zeigen(t, groesse: const Size(1280, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Fehler zeigt Nochmals und lädt neu', (t) async {
    final a = Attrappe();
    a.erzwungen['GET /api/vollmachten'] = (status: 503, json: {'error': 'Wartung'});
    await zeigen(t, attrappe: a);
    expect(find.text('Nochmals'), findsOneWidget);
    await t.tap(find.text('Nochmals'));
    await t.pumpAndSettle();
    await sichtbar(t, find.text('Hans Beispiel'));
    expect(find.text('Hans Beispiel'), findsOneWidget);
  });

  test('Abfrage im Hintergrund: erst still, dann „bitte unterschreiben“ und „aktiv“, Versammlung einmal je Frist', () async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    final k = HintergrundKontext(sitzung: s, speicher: AppSpeicher.imSpeicher(), imHintergrund: true);
    await vollmachtenAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty, reason: 'erstes Mal nur merken; die allgemeine Vollmacht gilt für die Versammlung');
    a.neueVollmachten();
    await vollmachtenAbfrage(k);
    final b = Benachrichtigung.attrappe!;
    expect(b.map((x) => x.titel), containsAll(['Bitte unterschreiben', 'Vollmacht ist aktiv']));
    expect(b.firstWhere((x) => x.titel == 'Bitte unterschreiben').ziel, '${zielVollmacht}7');
    expect(b.firstWhere((x) => x.titel == 'Vollmacht ist aktiv').ziel, '${zielVollmacht}8');
    expect(b.any((x) => x.ziel == zielVersammlung), isFalse);
    // widerrufen: „Vollmacht ist aktiv“ verschwindet, „Bitte unterschreiben“ bleibt
    await a.senden('POST', '/api/vollmachten/8/revoke', koerper: {'grund': 'Test'});
    await vollmachtenAbfrage(k);
    final titel = Benachrichtigung.attrappe!.map((x) => x.titel);
    expect(titel, contains('Bitte unterschreiben'));
    expect(titel, isNot(contains('Vollmacht ist aktiv')));
  });

  test('Abfrage: ohne Vollmacht und ohne offene Unterschrift erinnert die Versammlung (14 Tage)', () async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    // alle Entwürfe von Erika weg, ihre aktive allgemeine Vollmacht widerrufen: keine gilt für die Versammlung
    for (final id in [1, 2, 3]) {
      await a.senden('POST', '/api/vollmachten/$id/revoke', koerper: {'grund': 'Test'});
    }
    final k = HintergrundKontext(sitzung: s, speicher: AppSpeicher.imSpeicher(), imHintergrund: true);
    await vollmachtenAbfrage(k);
    final b = Benachrichtigung.attrappe!;
    expect(b.single.titel, 'Versammlung in 12 Tagen');
    expect(b.single.ziel, '${zielVersammlung}11');
    await vollmachtenAbfrage(k);
    expect(Benachrichtigung.attrappe!.length, 1, reason: 'bleibt, solange niemand vertritt');
    await k.meldungen('versammlung').zeigen(schluessel: 'versammlung-v99-14', titel: 'Abgesagt', text: '');
    await vollmachtenAbfrage(k);
    expect(Benachrichtigung.attrappe!.map((x) => x.titel), ['Versammlung in 12 Tagen']);
    Benachrichtigung.attrappe = [];
    await vollmachtenAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty, reason: 'je Versammlung und Frist einmal');
  });

  test('Kennung, Ordner und Logos passen zusammen', () {
    expect(appAngaben.kennung, 'ch.rosenweg4303.vollmachten');
    expect(appAngaben.ordner, 'rosenweg-vollmachten');
    for (final f in ['512', 'klein', 'verwaltung-512', 'verwaltung-klein']) {
      expect(File('assets/logo/${appAngaben.ordner}-$f.png').existsSync(), isTrue, reason: f);
    }
    expect(appAngaben.gruppe, RosenwegGruppe.bewohner);
    expect(appAngaben.farbGruppen, {RosenwegGruppe.verwaltung});
    expect(appAngaben.farbRechte, {'vollmachten'});
  });
}
