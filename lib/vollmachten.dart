// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Daten und Aufrufe der Haupt-API fuer Vollmachten (`/api/vollmachten`).
///
/// Wer was darf, entscheidet der Server und meldet es je Vollmacht (`darf_*`)
/// und oben auf der Liste; die App baut die Regeln nicht nach (Entscheide
/// Stefan 28.11.2026, klaerung-vollmachten.md).

DateTime? _iso(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
int? _ganz(Object? v) => v is int ? v : (v is num ? v.toInt() : (v is String ? int.tryParse(v) : null));
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
bool _ja(Object? v) => v == true;

/// `2026-11-28` (Datum ohne Zeit) → Datum; sonst ISO-Zeit lokal.
DateTime? _tag(Object? tag, Object? zeit) {
  if (tag is String && tag.length >= 10) {
    final d = DateTime.tryParse(tag.substring(0, 10));
    if (d != null) return d;
  }
  return _iso(zeit)?.toLocal();
}

const monate = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

/// `10. Dezember 2026`.
String langDatum(DateTime d) => '${d.day}. ${monate[d.month - 1]} ${d.year}';

/// `Do 10.12.2026, 18:30 Uhr`.
String terminText(DateTime d) {
  const tage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  return '${tage[d.weekday - 1]} ${datumText(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} Uhr';
}

/// `STWEG 3`, die MEG (8) heisst `MEG`.
String stwegText(int? n) => n == null ? 'ohne STWEG' : (n == 8 ? 'MEG' : 'STWEG $n');

/// Anteil 0.0085 → `0.85 %`; bei einer Wohnung lieber `85 / 1000`.
String quoteText(double anteil) {
  final p = anteil * 100;
  final s = p.toStringAsFixed(1);
  return '$s %';
}

enum Status {
  entwurf('Entwurf'),
  aktiv('Aktiv'),
  abgelaufen('Abgelaufen'),
  widerrufen('Widerrufen');

  const Status(this.text);
  final String text;

  static Status aus(Object? v) => Status.values.where((s) => s.name == v).firstOrNull ?? Status.entwurf;
}

const artenText = {'generell': 'Generell', 'spezifisch': 'Einzelgeschäft', 'auskunft': 'Auskunft (Datenschutz)'};
const bvTypenText = {'eigentuemer': 'Miteigentümer/in', 'verwaltung': 'Verwaltung', 'mieter': 'Mieter/in', 'extern': 'Externe Person'};

/// Ein Vollmachtgeber (bei Miteigentum mehrere, jeder unterschreibt selbst).
class Geber {
  Geber({this.id, required this.name, this.email, this.adresse, this.personId, this.signatur, this.unterschriebenAm, this.bestaetigung, this.hatPdf = false});

  final int? id;
  final String name;
  final String? email;
  final String? adresse;
  final int? personId;

  /// `digital` oder `papier`; null = noch offen.
  final String? signatur;
  final DateTime? unterschriebenAm;

  /// Art der Bestaetigung beim digitalen Signieren („Rosenweg-Konto, frisch angemeldet …“).
  final String? bestaetigung;
  final bool hatPdf;

  bool get unterschrieben => unterschriebenAm != null;

  factory Geber.aus(Map<String, dynamic> j) => Geber(
        id: _ganz(j['id']),
        name: _text(j['name']) ?? 'Unbekannt',
        email: _text(j['email']),
        adresse: _text(j['adresse']),
        personId: _ganz(j['person_id']),
        signatur: _text(j['signatur_typ']),
        unterschriebenAm: _iso(j['signed_at'])?.toLocal(),
        bestaetigung: _text(j['signed_bestaetigung']),
        hatPdf: _text(j['papier_pdf_path']) != null,
      );

  /// Fuer POST/PUT.
  Map<String, dynamic> get json => {
        'name': name,
        if (email != null) 'email': email,
        if (adresse != null) 'adresse': adresse,
        if (personId != null) 'person_id': personId,
      };
}

/// Eine Vollmacht, wie die API sie liefert (Liste und Einzelabfrage).
class Vollmacht {
  Vollmacht({
    required this.id,
    this.nummer,
    this.status = Status.entwurf,
    this.art = 'generell',
    this.stweg,
    this.wohnungId,
    this.wohnung,
    this.geber = const [],
    this.bevollmaechtigter = '',
    this.bvTyp = 'extern',
    this.bvEmail,
    this.bvTelefon,
    this.bvAdresse,
    this.bvPersonId,
    this.bvVerwaltungId,
    this.verwaltungFirma,
    this.geltungsbereich,
    this.gueltigAb,
    this.gueltigBis,
    this.terminId,
    this.terminTitel,
    this.terminStart,
    this.weisung,
    this.widerrufenAm,
    this.widerrufGrund,
    this.erstellt,
    this.hatPdf = false,
    this.ichGeber = false,
    this.ichBevollmaechtigter = false,
    this.ichUnterschrieben = false,
    this.darfBearbeiten = false,
    this.darfSignieren = false,
    this.darfHochladen = false,
    this.darfLoeschen = false,
    this.darfKi = false,
    this.darfWiderrufen = false,
    this.darfPapierAktivieren = false,
    this.json = const {},
  });

  final int id;

  /// Dokument-Nr. (8 Zeichen), steht auf dem PDF.
  final String? nummer;
  final Status status;
  final String art;
  final int? stweg;
  final int? wohnungId;
  final String? wohnung;
  final List<Geber> geber;
  final String bevollmaechtigter;
  final String bvTyp;
  final String? bvEmail;
  final String? bvTelefon;
  final String? bvAdresse;
  final int? bvPersonId;
  final int? bvVerwaltungId;
  final String? verwaltungFirma;
  final String? geltungsbereich;
  final DateTime? gueltigAb;
  final DateTime? gueltigBis;

  /// Versammlung (Termin der STWEG) und Weisung, falls angegeben.
  final int? terminId;
  final String? terminTitel;
  final DateTime? terminStart;
  final String? weisung;
  final DateTime? widerrufenAm;
  final String? widerrufGrund;
  final DateTime? erstellt;
  final bool hatPdf;

  final bool ichGeber;
  final bool ichBevollmaechtigter;
  final bool ichUnterschrieben;
  final bool darfBearbeiten;
  final bool darfSignieren;
  final bool darfHochladen;
  final bool darfLoeschen;
  final bool darfKi;
  final bool darfWiderrufen;
  final bool darfPapierAktivieren;

  /// Die Antwort der API (fuer das Bearbeiten-Formular).
  final Map<String, dynamic> json;

  String get titel => '${geber.isEmpty ? 'Vollmacht' : geber.map((g) => g.name).join(', ')} → $bevollmaechtigter';
  String get objekt => wohnung != null ? 'Wohnung $wohnung · ${stwegText(stweg)}' : stwegText(stweg);
  int get unterschrieben => geber.where((g) => g.unterschrieben).length;
  bool get mitVersammlung => terminId != null;

  /// Name der Versammlung, auch wenn der Termin inzwischen fehlt.
  String get versammlung => terminTitel ?? (terminId != null ? 'Versammlung (nicht mehr im Kalender)' : '');

  /// Gueltigkeit als Text: `ab 28.11.2026, bis auf Widerruf`.
  String get gueltigkeit =>
      '${gueltigAb != null ? 'ab ${datumText(gueltigAb!)}' : 'sofort'}, ${gueltigBis != null ? 'bis ${datumText(gueltigBis!)}' : 'bis auf Widerruf'}';

  /// Laeuft in hoechstens [tage] Tagen ab (aktiv, mit Ende)?
  bool laeuftBald(DateTime jetzt, {int tage = 30}) {
    final b = gueltigBis;
    if (status != Status.aktiv || b == null) return false;
    final rest = b.difference(DateTime(jetzt.year, jetzt.month, jetzt.day)).inDays;
    return rest >= 0 && rest <= tage;
  }

  factory Vollmacht.aus(Map<String, dynamic> j) {
    final liste = j['vollmachtgeber_liste'];
    final geber = [for (final g in (liste is List ? liste : const [])) if (g is Map<String, dynamic>) Geber.aus(g)];
    final status = Status.aus(j['status']);
    return Vollmacht(
      id: _ganz(j['id']) ?? 0,
      nummer: _text(j['doc_hash']),
      status: status,
      art: _text(j['art']) ?? 'generell',
      stweg: _ganz(j['stweg']),
      wohnungId: _ganz(j['wohnung_id']),
      wohnung: _text(j['wohnung_bezeichnung']),
      geber: geber.isEmpty && _text(j['vollmachtgeber_name']) != null
          ? [Geber(name: _text(j['vollmachtgeber_name'])!, email: _text(j['vollmachtgeber_email']))]
          : geber,
      bevollmaechtigter: _text(j['bevollmaechtigter_name']) ?? 'Unbekannt',
      bvTyp: _text(j['bevollmaechtigter_typ']) ?? 'extern',
      bvEmail: _text(j['bevollmaechtigter_email']),
      bvTelefon: _text(j['bevollmaechtigter_telefon']),
      bvAdresse: _text(j['bevollmaechtigter_adresse']),
      bvPersonId: _ganz(j['bevollmaechtigter_person_id']),
      bvVerwaltungId: _ganz(j['bevollmaechtigter_verwaltung_id']),
      verwaltungFirma: _text(j['verwaltung_firma']),
      geltungsbereich: _text(j['geltungsbereich']),
      gueltigAb: _tag(j['gueltig_ab_iso'], j['gueltig_ab']),
      gueltigBis: _tag(j['gueltig_bis_iso'], j['gueltig_bis']),
      terminId: _ganz(j['termin_id']),
      terminTitel: _text(j['termin_titel']),
      terminStart: _iso(j['termin_start'])?.toLocal(),
      weisung: _text(j['weisung']),
      widerrufenAm: _iso(j['widerrufen_am'])?.toLocal(),
      widerrufGrund: _text(j['widerrufen_grund']),
      erstellt: _iso(j['created_at'])?.toLocal(),
      hatPdf: _text(j['papier_pdf_path']) != null || geber.any((g) => g.hatPdf),
      ichGeber: _ja(j['ich_geber']),
      ichBevollmaechtigter: _ja(j['ich_bevollmaechtigter']),
      ichUnterschrieben: _ja(j['ich_unterschrieben']),
      darfBearbeiten: _ja(j['darf_bearbeiten']),
      darfSignieren: _ja(j['darf_signieren']),
      darfHochladen: _ja(j['darf_hochladen']),
      darfLoeschen: _ja(j['darf_loeschen']),
      darfKi: _ja(j['darf_ki']),
      darfWiderrufen: _ja(j['darf_widerrufen']),
      darfPapierAktivieren: _ja(j['darf_papier_aktivieren']),
      json: j,
    );
  }
}

/// Was oben auf der Liste steht: was das Konto darf.
class Kopf {
  Kopf({
    this.erteilen = false,
    this.fuerAndere = false,
    this.vorlagen = false,
    this.versammlungSehen = false,
    this.alle = false,
    this.stwegs = const [],
    this.ohneStweg = false,
  });

  /// Knopf „Neue Vollmacht“ (Eigentuemer, Verwaltung mit Recht, Technik, Praesident).
  final bool erteilen;
  final bool fuerAndere;
  final bool vorlagen;
  final bool versammlungSehen;

  /// Sicht auf fremde Vollmachten: alle (Technik/Praesident) oder die STWEGs.
  final bool alle;
  final List<int> stwegs;
  final bool ohneStweg;

  /// Sieht das Konto Vollmachten anderer (Reiter „STWEG“)?
  bool get sichtAufAndere => alle || stwegs.isNotEmpty || ohneStweg;

  factory Kopf.aus(Map<String, dynamic> j) {
    final s = j['sicht'] is Map ? (j['sicht'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return Kopf(
      erteilen: _ja(j['darf_erteilen']),
      fuerAndere: _ja(j['darf_erfassen_fuer_andere']),
      vorlagen: _ja(j['darf_vorlagen']),
      versammlungSehen: _ja(j['darf_versammlung_sehen']),
      alle: _ja(s['alle']),
      stwegs: [for (final n in (s['stwegs'] is List ? s['stwegs'] as List : const [])) if (_ganz(n) != null) _ganz(n)!],
      ohneStweg: _ja(s['ohne_stweg']),
    );
  }
}

/// Textvorlage fuer den Geltungsbereich.
class Vorlage {
  Vorlage({required this.id, required this.titel, this.beschreibung, required this.art, required this.geltungsbereich, this.gueltigkeit, this.stweg, this.darfBearbeiten = false});
  final int id;
  final String titel;
  final String? beschreibung;
  final String art;
  final String geltungsbereich;
  final String? gueltigkeit;

  /// null = fuer alle STWEGs.
  final int? stweg;
  final bool darfBearbeiten;

  factory Vorlage.aus(Map<String, dynamic> j) => Vorlage(
        id: _ganz(j['id']) ?? 0,
        titel: _text(j['titel']) ?? 'Vorlage',
        beschreibung: _text(j['beschreibung']),
        art: _text(j['art']) ?? 'generell',
        geltungsbereich: _text(j['geltungsbereich']) ?? '',
        gueltigkeit: _text(j['gueltigkeit_default']),
        stweg: _ganz(j['stweg']),
        darfBearbeiten: _ja(j['darf_bearbeiten']),
      );
}

/// Eine Versammlung der STWEG (Termin der Kategorie „Versammlung“).
class Versammlung {
  Versammlung({required this.id, required this.stweg, required this.titel, required this.start, this.ort});
  final int id;
  final int stweg;
  final String titel;
  final DateTime start;
  final String? ort;

  String get text => '$titel · ${terminText(start)}';

  factory Versammlung.aus(Map<String, dynamic> j) => Versammlung(
        id: _ganz(j['id']) ?? _ganz(j['termin_id']) ?? 0,
        stweg: _ganz(j['stweg']) ?? 0,
        titel: _text(j['titel']) ?? 'Versammlung',
        start: _iso(j['start'])?.toLocal() ?? DateTime.now(),
        ort: _text(j['ort']),
      );
}

/// Eine Wohnung mit Wertquote in der Vertretungsliste.
class WohnungQuote {
  WohnungQuote({required this.bezeichnung, this.zaehler, this.nenner});
  final String bezeichnung;
  final int? zaehler;
  final int? nenner;

  String get text => zaehler != null && nenner != null ? '$zaehler / $nenner' : 'ohne Wertquote';
}

/// „X vertritt Y“ an einer Versammlung.
class Vertretung {
  Vertretung({
    required this.id,
    this.nummer,
    required this.bevollmaechtigter,
    this.bvTyp,
    this.vollmachtgeber = const [],
    this.wohnungen = const [],
    this.anteil = 0,
    this.bezug = 'allgemein',
    this.art,
  });

  final int id;
  final String? nummer;
  final String bevollmaechtigter;
  final String? bvTyp;
  final List<String> vollmachtgeber;
  final List<WohnungQuote> wohnungen;

  /// Wertquote als Anteil 0..1.
  final double anteil;

  /// `versammlung` (nur diese) oder `allgemein` (gilt fuer jede Versammlung).
  final String bezug;
  final String? art;

  factory Vertretung.aus(Map<String, dynamic> j) => Vertretung(
        id: _ganz(j['id']) ?? 0,
        nummer: _text(j['doc_hash']),
        bevollmaechtigter: _text(j['bevollmaechtigter_name']) ?? 'Unbekannt',
        bvTyp: _text(j['bevollmaechtigter_typ']),
        vollmachtgeber: [for (final g in (j['vollmachtgeber'] is List ? j['vollmachtgeber'] as List : const [])) if (g is String) g],
        wohnungen: [
          for (final w in (j['wohnungen'] is List ? j['wohnungen'] as List : const []))
            if (w is Map<String, dynamic>)
              WohnungQuote(bezeichnung: _text(w['bezeichnung']) ?? '?', zaehler: _ganz(w['wertquote_zaehler']), nenner: _ganz(w['wertquote_nenner'])),
        ],
        anteil: j['wertquote_anteil'] is num ? (j['wertquote_anteil'] as num).toDouble() : 0,
        bezug: _text(j['bezug']) ?? 'allgemein',
        art: _text(j['art']),
      );
}

/// Noch nicht fertig unterschriebener Entwurf zu dieser Versammlung.
class OffeneVertretung {
  OffeneVertretung({required this.id, required this.bevollmaechtigter, this.vollmachtgeber = const [], this.unterschrieben = 0, this.von = 0});
  final int id;
  final String bevollmaechtigter;
  final List<String> vollmachtgeber;
  final int unterschrieben;
  final int von;
}

/// Antwort von `GET /api/vollmachten/versammlung/:id`.
class VertretungsListe {
  VertretungsListe({required this.versammlung, this.vertretungen = const [], this.offen = const [], this.summe = 0});
  final Versammlung versammlung;
  final List<Vertretung> vertretungen;
  final List<OffeneVertretung> offen;

  /// Summe der vertretenen Wertquoten (Anteil 0..1) – keine Stimmenzaehlung.
  final double summe;

  factory VertretungsListe.aus(Map<String, dynamic> j) => VertretungsListe(
        versammlung: Versammlung.aus((j['versammlung'] as Map?)?.cast<String, dynamic>() ?? const {}),
        vertretungen: [for (final v in (j['vertretungen'] is List ? j['vertretungen'] as List : const [])) if (v is Map<String, dynamic>) Vertretung.aus(v)],
        offen: [
          for (final v in (j['offen'] is List ? j['offen'] as List : const []))
            if (v is Map<String, dynamic>)
              OffeneVertretung(
                id: _ganz(v['id']) ?? 0,
                bevollmaechtigter: _text(v['bevollmaechtigter_name']) ?? 'Unbekannt',
                vollmachtgeber: [for (final g in (v['vollmachtgeber'] is List ? v['vollmachtgeber'] as List : const [])) if (g is String) g],
                unterschrieben: _ganz(v['unterschrieben']) ?? 0,
                von: _ganz(v['von']) ?? 0,
              ),
        ],
        summe: j['summe_wertquote_anteil'] is num ? (j['summe_wertquote_anteil'] as num).toDouble() : 0,
      );
}

/// Eine Meldung der Neuigkeiten (Benachrichtigungen).
class Meldung {
  Meldung({required this.id, this.nummer, this.von, this.bevollmaechtigter, this.tage, this.gueltigBis});
  final int id;
  final String? nummer;
  final String? von;
  final String? bevollmaechtigter;
  final int? tage;
  final String? gueltigBis;

  factory Meldung.aus(Map<String, dynamic> j) => Meldung(
        id: _ganz(j['id']) ?? 0,
        nummer: _text(j['doc_hash']),
        von: _text(j['von']),
        bevollmaechtigter: _text(j['bevollmaechtigter']),
        tage: _ganz(j['tage']),
        gueltigBis: _text(j['gueltig_bis']),
      );
}

/// Bevorstehende Versammlung mit Stand der eigenen Vollmacht (Erinnerung).
class VersammlungsErinnerung {
  VersammlungsErinnerung({required this.terminId, required this.titel, required this.start, required this.stweg, required this.tage, required this.vertreten, this.offen = const []});
  final int terminId;
  final String titel;
  final DateTime start;
  final int stweg;
  final int tage;

  /// Eine aktive Vollmacht gilt fuer diese Versammlung.
  final bool vertreten;

  /// Entwuerfe zu dieser Versammlung, die ich noch nicht unterschrieben habe.
  final List<int> offen;
}

/// Antwort von `GET /api/vollmachten/neuigkeiten`.
class Neues {
  Neues({
    this.unterschreiben = const [],
    this.aktiv = const [],
    this.widerrufen = const [],
    this.neuAktiv = const [],
    this.laeuftAb = const [],
    this.versammlungen = const [],
  });
  final List<Meldung> unterschreiben;
  final List<Meldung> aktiv;
  final List<Meldung> widerrufen;
  final List<Meldung> neuAktiv;
  final List<Meldung> laeuftAb;
  final List<VersammlungsErinnerung> versammlungen;

  factory Neues.aus(Map<String, dynamic> j) {
    List<Meldung> m(String k) => [for (final x in (j[k] is List ? j[k] as List : const [])) if (x is Map<String, dynamic>) Meldung.aus(x)];
    return Neues(
      unterschreiben: m('unterschreiben'),
      aktiv: m('aktiv'),
      widerrufen: m('widerrufen'),
      neuAktiv: m('neu_aktiv'),
      laeuftAb: m('laeuft_ab'),
      versammlungen: [
        for (final x in (j['versammlungen'] is List ? j['versammlungen'] as List : const []))
          if (x is Map<String, dynamic>)
            VersammlungsErinnerung(
              terminId: _ganz(x['termin_id']) ?? 0,
              titel: _text(x['titel']) ?? 'Versammlung',
              start: _iso(x['start'])?.toLocal() ?? DateTime.now(),
              stweg: _ganz(x['stweg']) ?? 0,
              tage: _ganz(x['tage']) ?? 99,
              vertreten: _ja(x['vertreten']),
              offen: [for (final i in (x['offen'] is List ? x['offen'] as List : const [])) if (_ganz(i) != null) _ganz(i)!],
            ),
      ],
    );
  }
}

/// Wohnung, fuer die das Konto erteilen darf.
class MeineWohnung {
  MeineWohnung({required this.id, required this.bezeichnung, this.stweg});
  final int id;
  final String bezeichnung;
  final int? stweg;
  String get text => '$bezeichnung · ${stwegText(stweg)}';
}

/// Kontakt aus der Objektverwaltung (Miteigentuemer, Verwalter, Mieter).
class Kontakt {
  Kontakt({required this.name, this.email, this.telefon, this.adresse, required this.rolle, this.personId, this.wohnungId, this.wohnung, this.stweg});
  final String name;
  final String? email;
  final String? telefon;
  final String? adresse;
  final String rolle;
  final int? personId;
  final int? wohnungId;
  final String? wohnung;
  final int? stweg;

  String get rolleText => const {'eigentuemer': 'Miteigentümer/in', 'verwalter': 'Verwalter', 'mieter': 'Mieter/in', 'bewohner': 'Bewohner/in'}[rolle] ?? rolle;

  /// Typ der Vollmacht (`bevollmaechtigter_typ`) zu dieser Rolle.
  String get bvTyp => const {'eigentuemer': 'eigentuemer', 'mieter': 'mieter', 'verwalter': 'verwaltung', 'bewohner': 'mieter'}[rolle] ?? 'extern';

  factory Kontakt.aus(Map<String, dynamic> j) => Kontakt(
        name: _text(j['name']) ?? 'Unbekannt',
        email: _text(j['email']),
        telefon: _text(j['telefon']),
        adresse: _text(j['adresse']),
        rolle: _text(j['rolle']) ?? 'bewohner',
        personId: _ganz(j['person_id']),
        wohnungId: _ganz(j['wohnung_id']),
        wohnung: _text(j['wohnung_bezeichnung']),
        stweg: _ganz(j['stweg']),
      );
}

/// Verwaltungsfirma (Bevollmaechtigte).
class Verwaltung {
  Verwaltung({required this.id, required this.firma, this.stweg, this.email, this.telefon, this.adresse});
  final int id;
  final String firma;
  final int? stweg;
  final String? email;
  final String? telefon;
  final String? adresse;

  factory Verwaltung.aus(Map<String, dynamic> j) => Verwaltung(
        id: _ganz(j['id']) ?? 0,
        firma: _text(j['firma_name']) ?? 'Verwaltung',
        stweg: _ganz(j['stweg']),
        email: _text(j['email']),
        telefon: _text(j['telefon']),
        adresse: _text(j['adresse']),
      );
}

/// Person aus der Suche (Name und E-Mail).
class Person {
  Person({this.id, required this.name, this.email});
  final int? id;
  final String name;
  final String? email;

  factory Person.aus(Map<String, dynamic> j) => Person(id: _ganz(j['id']), name: _text(j['name']) ?? 'Unbekannt', email: _text(j['email']));
}

/// Ergebnis der KI-Pruefung (`POST /:id/verify-ai`).
class KiErgebnis {
  KiErgebnis({required this.bewertung, this.kommentar, this.auffaelligkeiten = const [], this.fehlendeNamen = const [], this.hashGefunden = false, this.unterschriften});
  final String bewertung;
  final String? kommentar;
  final List<String> auffaelligkeiten;
  final List<String> fehlendeNamen;
  final bool hashGefunden;
  final int? unterschriften;

  factory KiErgebnis.aus(Map<String, dynamic> j) => KiErgebnis(
        bewertung: _text(j['gesamtbewertung']) ?? 'problem',
        kommentar: _text(j['kommentar']),
        auffaelligkeiten: [for (final x in (j['auffaelligkeiten'] is List ? j['auffaelligkeiten'] as List : const [])) '$x'],
        fehlendeNamen: [for (final x in (j['fehlende_namen'] is List ? j['fehlende_namen'] as List : const [])) '$x'],
        hashGefunden: _ja(j['hash_gefunden']),
        unterschriften: _ganz(j['unterschriften_indikatoren']),
      );
}

/// Alles, was an die API geht, wenn eine Vollmacht angelegt oder geaendert wird.
class VollmachtEntwurf {
  VollmachtEntwurf({
    this.geber = const [],
    this.bvTyp = 'extern',
    this.bvName = '',
    this.bvEmail,
    this.bvTelefon,
    this.bvAdresse,
    this.bvPersonId,
    this.bvVerwaltungId,
    this.art = 'generell',
    this.geltungsbereich,
    this.wohnungId,
    this.stweg,
    this.gueltigAb,
    this.gueltigBis,
    this.terminId,
    this.weisung,
  });

  final List<Geber> geber;
  final String bvTyp;
  final String bvName;
  final String? bvEmail;
  final String? bvTelefon;
  final String? bvAdresse;
  final int? bvPersonId;
  final int? bvVerwaltungId;
  final String art;
  final String? geltungsbereich;
  final int? wohnungId;
  final int? stweg;
  final DateTime? gueltigAb;
  final DateTime? gueltigBis;
  final int? terminId;
  final String? weisung;

  static String _d(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Koerper fuer `POST /api/vollmachten` bzw. `PUT /api/vollmachten/:id`.
  /// Die Felder `vollmachtgeber_*` bleiben der erste Geber (wie die Web-Seite).
  Map<String, dynamic> get json {
    final g = geber.first;
    return {
      'vollmachtgeber_name': g.name,
      'vollmachtgeber_email': g.email ?? '',
      'vollmachtgeber_adresse': g.adresse ?? '',
      if (g.personId != null) 'vollmachtgeber_person_id': g.personId,
      'vollmachtgeber': [for (final x in geber) x.json],
      'bevollmaechtigter_typ': bvTyp,
      'bevollmaechtigter_name': bvName,
      'bevollmaechtigter_email': bvEmail ?? '',
      'bevollmaechtigter_telefon': bvTelefon ?? '',
      'bevollmaechtigter_adresse': bvAdresse ?? '',
      'bevollmaechtigter_person_id': bvPersonId,
      'bevollmaechtigter_verwaltung_id': bvVerwaltungId,
      'art': art,
      'geltungsbereich': geltungsbereich ?? '',
      'wohnung_id': wohnungId,
      'stweg': stweg,
      'gueltig_ab': gueltigAb == null ? null : _d(gueltigAb!),
      'gueltig_bis': gueltigBis == null ? '' : _d(gueltigBis!),
      'termin_id': terminId,
      'weisung': terminId == null ? '' : (weisung ?? ''),
    };
  }
}

/// Hochladen statt ueber den Datei-Transfer der Basis (Attrappe, Tests).
typedef Upload = Future<void> Function(String pfad, DateiDaten datei);

class VollmachtApi {
  VollmachtApi(this.api, [this.dateien, this.upload]);
  final RosenwegApi api;

  /// Datei-Transfer der Basis (Upload der unterschriebenen PDF).
  final RosenwegDateien? dateien;
  final Upload? upload;

  /// Wie die Web-Seite: `GET /api/vollmachten` mit Kopf (Rechte des Kontos).
  Future<(Kopf, List<Vollmacht>)> liste() async {
    final j = await api.objekt('/api/vollmachten');
    return (
      Kopf.aus(j),
      [for (final v in (j['vollmachten'] is List ? j['vollmachten'] as List : const [])) if (v is Map<String, dynamic>) Vollmacht.aus(v)],
    );
  }

  Future<Vollmacht> eine(int id) async => Vollmacht.aus(await api.objekt('/api/vollmachten/$id'));

  Future<Neues> neuigkeiten() async => Neues.aus(await api.objekt('/api/vollmachten/neuigkeiten'));

  static String pdfPfad(int id) => '/api/vollmachten/$id/pdf';

  /// Vorlage-PDF erzwingen (auch wenn schon eine unterschriebene hochgeladen wurde).
  static String vorlagePdfPfad(int id) => '/api/vollmachten/$id/pdf?template=1';

  Future<Vollmacht> anlegen(VollmachtEntwurf e) async => Vollmacht.aus(_obj(await api.post('/api/vollmachten', e.json)));

  Future<Vollmacht> aendern(int id, VollmachtEntwurf e) async => Vollmacht.aus(_obj(await api.put('/api/vollmachten/$id', e.json)));

  Future<void> loeschen(int id) => api.delete('/api/vollmachten/$id');

  Future<void> widerrufen(int id, String? grund) => api.post('/api/vollmachten/$id/revoke', {'grund': grund ?? ''});

  /// Digital signieren – mit dem Rosenweg-Konto verlangt der Server eine frische
  /// Anmeldung (403 `reauth`, die App holt sie ueber [mitBestaetigung]); mit der
  /// Karte bzw. am geteilten Telefon den Nachweis aus [signaturBestaetigen]
  /// ([bestaetigung], 403 `karte_bestaetigung` ohne).
  Future<Map<String, dynamic>> signieren(int id, {String? bestaetigung}) async =>
      _obj(await api.post('/api/vollmachten/$id/sign-digital', bestaetigung == null ? null : {'bestaetigung': bestaetigung}));

  /// Karte erneut vorgelegt ({methode: karte, uid}) bzw. Anmelde-QR aus dem Konto
  /// gescannt ({methode: qr, code}) -> {bestaetigung, gueltig_s, ablauf, text}.
  Future<Map<String, dynamic>> signaturBestaetigen(int id, Map<String, dynamic> nachweis) async =>
      _obj(await api.post('/api/vollmachten/$id/sign-bestaetigung', nachweis));

  Future<void> papierAktivieren(int id) => api.post('/api/vollmachten/$id/activate-paper');

  /// Unterschriebene PDF (aus Fotos) hochladen. [alsAdmin]: Technik/Praesident
  /// zeichnen alle offenen Geber.
  Future<void> hochladen(int id, DateiDaten pdf, {bool alsAdmin = false, Fortschritt? fortschritt}) async {
    final pfad = '/api/vollmachten/$id/upload-signed${alsAdmin ? '?als=admin' : ''}';
    final u = upload;
    if (u != null) return u(pfad, pdf);
    final d = dateien;
    if (d == null) throw StateError('Kein Datei-Transfer');
    await d.hochladen(pfad, pdf, inhaltstyp: 'application/pdf', fortschritt: fortschritt);
  }

  /// KI-Pruefung: die PDF geht an einen externen Dienst – nur nach Bestaetigung.
  Future<KiErgebnis> kiPruefen(int id) async => KiErgebnis.aus(_obj(await api.post('/api/vollmachten/$id/verify-ai', {'bestaetigt_extern': true})));

  Future<List<Vorlage>> vorlagen() async {
    final j = await api.objekt('/api/vollmachten/templates');
    return [for (final v in (j['templates'] is List ? j['templates'] as List : const [])) if (v is Map<String, dynamic>) Vorlage.aus(v)];
  }

  Future<void> vorlageSpeichern(int? id, {required String titel, String? beschreibung, required String art, required String geltungsbereich, int? stweg}) {
    final k = {'titel': titel, 'beschreibung': beschreibung ?? '', 'art': art, 'geltungsbereich': geltungsbereich, 'stweg': stweg};
    return id == null ? api.post('/api/vollmachten/templates', k) : api.put('/api/vollmachten/templates/$id', k);
  }

  Future<void> vorlageLoeschen(int id) => api.delete('/api/vollmachten/templates/$id');

  Future<List<MeineWohnung>> meineWohnungen() async {
    final j = await api.objekt('/api/vollmachten/lookup/my-wohnungen');
    return [
      for (final w in (j['wohnungen'] is List ? j['wohnungen'] as List : const []))
        if (w is Map<String, dynamic>) MeineWohnung(id: _ganz(w['id']) ?? 0, bezeichnung: _text(w['bezeichnung']) ?? '?', stweg: _ganz(w['stweg'])),
    ];
  }

  Future<List<Kontakt>> kontakte({String? rolle}) async {
    final j = await api.objekt('/api/vollmachten/lookup/my-kontakte${rolle == null ? '' : '?rolle=$rolle'}');
    return [for (final k in (j['kontakte'] is List ? j['kontakte'] as List : const [])) if (k is Map<String, dynamic>) Kontakt.aus(k)];
  }

  Future<List<Verwaltung>> verwaltungen() async {
    final j = await api.objekt('/api/vollmachten/lookup/verwaltungen');
    return [for (final v in (j['verwaltungen'] is List ? j['verwaltungen'] as List : const [])) if (v is Map<String, dynamic>) Verwaltung.aus(v)];
  }

  Future<List<Person>> personen(String suche) async {
    final j = await api.objekt('/api/vollmachten/lookup/personen?q=${Uri.encodeQueryComponent(suche)}');
    return [for (final p in (j['personen'] is List ? j['personen'] as List : const [])) if (p is Map<String, dynamic>) Person.aus(p)];
  }

  Future<List<Versammlung>> versammlungen(int stweg) async {
    final j = await api.objekt('/api/vollmachten/lookup/versammlungen?stweg=$stweg');
    return [for (final v in (j['versammlungen'] is List ? j['versammlungen'] as List : const [])) if (v is Map<String, dynamic>) Versammlung.aus(v)];
  }

  Future<VertretungsListe> vertretungen(int terminId) async => VertretungsListe.aus(await api.objekt('/api/vollmachten/versammlung/$terminId'));

  /// Technik/Praesident: fuer alle Verwalter Entwuerfe anlegen.
  Future<Map<String, dynamic>> verwalterEntwuerfe() async => _obj(await api.post('/api/vollmachten/bootstrap-verwalter'));

  static Map<String, dynamic> _obj(Object? j) => j is Map<String, dynamic> ? j : const {};
}
