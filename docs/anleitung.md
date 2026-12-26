# Rosenweg Vollmachten – Anleitung

Vollmachten für die Versammlung: erteilen, digital signieren oder als Foto-PDF hochladen, ansehen und drucken; Verwaltung und Ausschuss sehen, wer wen vertritt.

## Installieren

Auf [www.rosenweg4303.ch/apps](https://www.rosenweg4303.ch/apps) die Datei für das
eigene Gerät laden. An den Rosenweg-Stationen ist die App schon da (Startmenü,
Bereich „Rosenweg“).

## Anmelden

Beim ersten Start „Mit Rosenweg-Konto anmelden“, die Rosenweg-Karte an den Leser
halten oder den QR-Code mit dem Handy bestätigen. An den Stationen geht es ohne
Eingabe (Domänenanmeldung). Auf den geteilten Telefonen meldet die Karte am
Telefon an – in der App gibt es dann kein „Abmelden“.

## Bedienung

## Farbe

Die App ist **rot** für Eigentümer, Mieter und Bevollmächtigte. **Blau** wird sie für Ausschuss und Verwaltung mit dem Recht „Vollmachten“ (mindestens lesen), **grün** für Technik und Präsident.

## Bereiche

- **Erteilt**: Ihre Vollmachten (Sie sind Vollmachtgeber). „Neue Vollmacht“ gibt es nur für Eigentümer und Wohnungs-Verwalter (Mieter nicht).
- **Mich betreffend**: Vollmachten, mit denen Sie andere vertreten – auch als Person oder als Mitglied der Verwaltungsfirma.
- **STWEG** bzw. **Alle** (Ausschuss, Verwaltung mit Recht, Technik, Präsident): alle Vollmachten der STWEG mit Suche und Filter, dazu **Wer vertritt wen** je Versammlung mit Wertquote (die App zählt keine Stimmen).
- **Vorlagen**: Textbausteine für den Umfang, je STWEG (global nur Technik/Präsident).

## Vollmacht erteilen

1. **Neue Vollmacht**: Wohnung, Vollmachtgeber (bei Miteigentum alle), Bevollmächtigte, Art, Umfang (auch aus einer Vorlage), Gültigkeit.
2. Optional **Versammlung** aus dem Kalender der STWEG und eine **Weisung** (wie abgestimmt werden soll). Sie steht auf dem PDF.
3. **Entwurf speichern**. Gültig wird die Vollmacht erst, wenn alle Vollmachtgeber unterschrieben haben.

## Unterschreiben

- **Digital signieren**: einfache elektronische Signatur (ZertES Art. 2). Mit dem Rosenweg-Konto bestätigen Sie kurz mit einer frischen Anmeldung. Mit der Karte angemeldet (auch am geteilten Telefon) bestätigen Sie direkt davor noch einmal: **Rosenweg-Karte hinhalten** oder einen **Anmelde-QR aus dem Rosenweg-Konto scannen** (Portal → rosenweg4303.ch/smartphones → „App auf eigenem Handy“). Die Bestätigung gilt 2 Minuten und nur für diese Vollmacht. Auf dem PDF stehen Name, Zeit und Art der Bestätigung (z. B. „Rosenweg-Karte … erneut vorgelegt“). Nie über Zugangstoken oder MCP.
  Hinweis zur Beweiskraft: Rechtlich ist es jedes Mal dieselbe einfache elektronische Signatur. Die Karte ist aber ein schwächerer Nachweis als das Konto, weil sich ihre Seriennummer kopieren lässt. Wer eine Vollmacht prüft, sieht auf dem PDF, womit bestätigt wurde (Haupt-API, docs/sicherheit.md 4.11).
- **Papier**: *Drucken* (Systemdialog, an den Stationen auf den Hausdrucker), unterschreiben, dann **Unterschriebene Seiten hochladen**: jede Seite fotografieren, die App macht daraus eine PDF. Oder eine fertige PDF wählen.
- Danach: **PDF ansehen**, **Teilen**, **Widerrufen** (Vollmachtgeber, Technik, Präsident), **Löschen** (Entwürfe).
- Verwaltung mit Schreibrecht: **Papier aktivieren**, wenn das Original vorliegt. **Von der KI prüfen** (Verwaltung, Technik, Präsident) nur auf Knopfdruck und nach dem Hinweis, dass die PDF an einen externen Dienst (OpenRouter, Anthropic) geht.

## Benachrichtigungen

Ohne Push-Dienst und ohne Mail, über die Abfrage im Hintergrund (Android etwa alle 15 Minuten): „Bitte unterschreiben“, „Vollmacht ist aktiv/widerrufen“, Verwaltung „Neue aktive Vollmacht“, „Läuft in n Tagen ab“ (30 Tage vorher) und die Erinnerung an die Versammlung **14 und 3 Tage vorher**, wenn noch keine Vollmacht gilt oder eine Unterschrift fehlt.

## Geteilte Telefone

Ansehen und **digital signieren** (mit Karte oder Anmelde-QR, siehe oben). Keine PDF und kein Hochladen, weil es dort keine Dateien gibt. Dafür das eigene Gerät oder eine Station nehmen.

## Aktualisieren

Die App meldet neue Fassungen selbst („Neue Fassung verfügbar“). Auf den
Stationen und mit Rosenweg Gerät aktualisiert die Technik, dort kommt kein
Hinweis.
