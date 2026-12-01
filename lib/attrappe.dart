// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:pdf/widgets.dart' as pw;
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'vollmachten.dart';

/// Wer die Vorfuehrung bedient.
enum Nutzer {
  /// Eigentuemerin in STWEG 3 (Haus 9): erteilt, signiert, laedt hoch.
  eigentuemerin(['r9-eigentuemer']),

  /// Mieter: sieht nur „Mich betreffend“.
  mieter(['r9-bewohner']),

  /// Ausschuss STWEG 3 (zugleich Eigentuemerin): sieht die Vollmachten der STWEG, pflegt Vorlagen.
  ausschuss(['r9-eigentuemer', 'stweg3-ausschuss']),

  /// Verwaltung STWEG 3 mit Recht „Vollmachten: schreiben“.
  verwaltung(['stweg3-verwaltung']),

  /// Technik: alles.
  technik(['technik']);

  const Nutzer(this.gruppen);
  final List<String> gruppen;
}

/// Antwortet wie die Haupt-API (Vollmachten), mit erfundenen Daten – keine
/// echten Personen, Wohnungen oder Vollmachten. Fuer Tests, Bildschirmfotos
/// und Entwicklung ohne Server (--dart-define=RW_ATTRAPPE=1).
///
/// Erika Muster wohnt in STWEG 3 (Haus 9, Wohnung 9.EG.1), ihr Mann Max ist
/// Miteigentuemer. Die Rechte rechnet die Attrappe so, wie es der Server
/// meldet (`darf_*`), damit die App ohne eigene Regeln getestet wird.
class Attrappe implements Transport {
  Attrappe({this.person = Nutzer.eigentuemerin, this.geteiltesTelefon = false}) {
    _anlegen();
  }

  final Nutzer person;
  final bool geteiltesTelefon;

  /// Mit der Karte angemeldet (am geteilten Telefon immer): signieren nur mit Nachweis.
  bool get mitKarte => geteiltesTelefon;

  /// Karte der Person bzw. ein Anmelde-QR aus ihrem Konto (fuer den Nachweis beim Signieren).
  static const karteUid = '04D4C227C22A81';
  static const kontoQr = 'RWAPP1:attrappe-konto-qr-0001';
  final anfragen = <({String methode, String pfad, Object? koerper})>[];
  final erzwungen = <String, ApiAntwort>{};

  /// Hochgeladene PDFs (Pfad → Datei), fuer Tests.
  final hochgeladen = <(String, DateiDaten)>[];

  /// Erika Muster (alle ausser dem Mieter).
  static const ichEmail = 'erika.muster@example.org';

  /// Wer vor dem Bildschirm sitzt: der Mieter ist Lea Probst (nur bevollmaechtigt).
  String get email => person == Nutzer.mieter ? 'lea.probst@example.org' : ichEmail;
  String get _name => person == Nutzer.mieter ? 'Lea Probst' : 'Erika Muster';

  bool get _tp => person == Nutzer.technik;
  bool get _sicht => person == Nutzer.ausschuss || person == Nutzer.verwaltung || _tp;
  bool get _eigentuemer => person == Nutzer.eigentuemerin || person == Nutzer.ausschuss || _tp;

  final _vm = <Map<String, dynamic>>[];
  final _vorlagen = <Map<String, dynamic>>[];
  int _nr = 100;

  Map<String, dynamic> _geber(int id, String name, String email, {String? signiert, String? bestaetigung, bool pdf = false}) => {
        'id': id,
        'name': name,
        'email': email,
        'signatur_typ': signiert == null ? null : (pdf ? 'papier' : 'digital'),
        'signed_at': signiert,
        'signed_bestaetigung': bestaetigung,
        'papier_pdf_path': pdf ? 'Vollmachten/x.pdf' : null,
      };

  Map<String, dynamic> _v(
    int id,
    String hash,
    String status,
    List<Map<String, dynamic>> geber,
    String bv, {
    String bvTyp = 'extern',
    String? bvEmail,
    String art = 'generell',
    int stweg = 3,
    int? wohnung = 301,
    String? wohnungText = '9.EG.1',
    int? termin,
    String? weisung,
    String ab = '2026-11-01',
    String? bis,
    String? ersteller,
    String? geltung = 'An Versammlungen der STWEG teilnehmen und abstimmen.',
    String? verwaltung,
    int? verwaltungId,
  }) =>
      {
        'id': id,
        'doc_hash': hash,
        'status': status,
        'art': art,
        'stweg': stweg,
        'wohnung_id': wohnung,
        'wohnung_bezeichnung': wohnungText,
        'vollmachtgeber_name': geber.first['name'],
        'vollmachtgeber_email': geber.first['email'],
        'vollmachtgeber_liste': geber,
        'bevollmaechtigter_name': bv,
        'bevollmaechtigter_typ': bvTyp,
        'bevollmaechtigter_email': bvEmail,
        'bevollmaechtigter_verwaltung_id': verwaltungId,
        'verwaltung_firma': verwaltung,
        'geltungsbereich': geltung,
        'gueltig_ab_iso': ab,
        'gueltig_bis_iso': bis,
        'termin_id': termin,
        'termin_titel': termin == 11 ? 'Ordentliche Eigentümerversammlung 2026' : (termin == 12 ? 'Ausserordentliche Versammlung' : null),
        'termin_start': termin == 11 ? '2026-12-10T17:30:00Z' : (termin == 12 ? '2027-03-18T17:30:00Z' : null),
        'weisung': weisung,
        'created_by_user_email': ersteller ?? ichEmail,
        'updated_at': '2026-11-27T09:00:00Z',
        'vg_total': geber.length,
        'vg_signed': geber.where((g) => g['signed_at'] != null).length,
      };

  void _anlegen() {
    _vorlagen.addAll([
      {'id': 1, 'titel': 'Vertretung an der Versammlung', 'art': 'generell', 'geltungsbereich': 'An Versammlungen der STWEG teilnehmen, das Stimmrecht ausüben und Anträge stellen.', 'stweg': null},
      {'id': 2, 'titel': 'Nur Auskunft (STWEG 3)', 'art': 'auskunft', 'geltungsbereich': 'Auskünfte über meine Wohnung bei der Verwaltung einholen.', 'stweg': 3},
    ]);
    _vm.addAll([
      // 1 aktiv, von mir erteilt an einen Miteigentuemer, allgemein
      _v(1, 'KX4M8R2T', 'aktiv', [_geber(1, 'Erika Muster', ichEmail, signiert: '2026-11-02T10:15:00Z', bestaetigung: 'Rosenweg-Konto, frisch angemeldet in der App am 02.11.2026 um 11:14 Uhr')], 'Hans Beispiel',
          bvTyp: 'eigentuemer', bvEmail: 'hans.beispiel@example.org', bis: '2027-12-31'),
      // 2 Entwurf fuer die Versammlung, beide Miteigentuemer, Erika hat unterschrieben, Max noch nicht
      _v(2, 'PQ7W3N5B', 'entwurf', [
        _geber(2, 'Erika Muster', ichEmail, signiert: '2026-11-25T08:00:00Z', bestaetigung: 'Rosenweg-Konto, frisch angemeldet in der App am 25.11.2026 um 09:00 Uhr'),
        _geber(3, 'Max Muster', 'max.muster@example.org'),
      ], 'Muster Immobilien AG',
          bvTyp: 'verwaltung', art: 'spezifisch', termin: 11, weisung: 'Traktandum 4 (Fassadensanierung): Ja, höchstens CHF 180’000.', verwaltung: 'Muster Immobilien AG', verwaltungId: 5),
      // 3 Entwurf von Max, Erika soll unterschreiben
      _v(3, 'ZD6H9C4F', 'entwurf', [_geber(4, 'Erika Muster', ichEmail), _geber(5, 'Max Muster', 'max.muster@example.org', signiert: '2026-11-26T18:00:00Z')], 'Lea Probst',
          bvTyp: 'mieter', bvEmail: 'lea.probst@example.org', art: 'spezifisch', termin: 12, ersteller: 'max.muster@example.org', geltung: 'Mich an der Versammlung vertreten.'),
      // 4 betrifft mich: Peter Probe bevollmaechtigt Erika
      _v(4, 'AB2E7G5K', 'aktiv', [_geber(6, 'Peter Probe', 'peter.probe@example.org', signiert: '2026-11-10T12:00:00Z', bestaetigung: 'Rosenweg-Konto, frisch angemeldet im Portal am 10.11.2026 um 13:00 Uhr')], 'Erika Muster',
          bvTyp: 'eigentuemer', bvEmail: ichEmail, stweg: 3, wohnung: 304, wohnungText: '9.2OG.1', ersteller: 'peter.probe@example.org', geltung: 'Mich an der Versammlung vertreten und für mich abstimmen.'),
      // 5 abgelaufen
      _v(5, 'MN5R8T3Y', 'abgelaufen', [_geber(7, 'Erika Muster', ichEmail, signiert: '2025-01-05T12:00:00Z')], 'Hans Beispiel', bvTyp: 'eigentuemer', ab: '2025-01-01', bis: '2025-12-31', art: 'spezifisch'),
      // 6 fremde Vollmacht einer anderen Wohnung (nur Sicht fuer Ausschuss/Verwaltung/Technik)
      _v(6, 'HJ3K6P9S', 'aktiv', [_geber(8, 'Peter Probe', 'peter.probe@example.org', signiert: '2026-11-12T12:00:00Z', pdf: true)], 'Muster Immobilien AG',
          bvTyp: 'verwaltung', wohnung: 305, wohnungText: '9.3OG.1', ersteller: 'peter.probe@example.org', verwaltung: 'Muster Immobilien AG', verwaltungId: 5, termin: 11),
    ]);
  }

  /// Fuer Tests: Max legt einen Entwurf an (Erika soll unterschreiben) und Lea
  /// bevollmaechtigt Erika neu.
  void neueVollmachten() {
    _vm.addAll([
      _v(7, 'QW2E4R6T', 'entwurf', [_geber(70, 'Erika Muster', ichEmail), _geber(71, 'Max Muster', 'max.muster@example.org', signiert: '2026-11-28T08:00:00Z')], 'Hans Beispiel',
          bvTyp: 'eigentuemer', ersteller: 'max.muster@example.org'),
      _v(8, 'YU8I0O2P', 'aktiv', [_geber(80, 'Peter Probe', 'peter.probe@example.org', signiert: '2026-11-28T09:00:00Z')], 'Erika Muster',
          bvTyp: 'eigentuemer', bvEmail: ichEmail, wohnung: 304, wohnungText: '9.2OG.1', ersteller: 'peter.probe@example.org'),
    ]);
  }

  bool _istMeine(Map<String, dynamic> v) => (v['vollmachtgeber_liste'] as List).any((g) => g['email'] == email);
  bool _fuerMich(Map<String, dynamic> v) => v['bevollmaechtigter_email'] == email || (person == Nutzer.verwaltung && v['bevollmaechtigter_verwaltung_id'] == 5);

  /// Zeile wie sie der Server liefert: mit Rechten je Vollmacht.
  Map<String, dynamic> _zeile(Map<String, dynamic> v) {
    final geber = _istMeine(v);
    final entwurf = v['status'] == 'entwurf';
    final signiert = (v['vg_signed'] as int) > 0;
    final meineOffen = (v['vollmachtgeber_liste'] as List).any((g) => g['email'] == email && g['signed_at'] == null);
    final hatPdf = (v['vollmachtgeber_liste'] as List).any((g) => g['papier_pdf_path'] != null);
    final ersteller = v['created_by_user_email'] == email;
    return {
      ...v,
      'ich_geber': geber,
      'ich_bevollmaechtigter': _fuerMich(v),
      'ich_unterschrieben': geber && !meineOffen,
      'darf_bearbeiten': entwurf && !signiert && (_tp || geber || ersteller),
      'darf_signieren': entwurf && meineOffen && _eigentuemer,
      'darf_hochladen': _tp || (entwurf && geber && _eigentuemer && !geteiltesTelefon),
      'darf_loeschen': _tp || ((geber || ersteller) && entwurf),
      'darf_ki': (person == Nutzer.verwaltung || _tp) && hatPdf,
      'darf_widerrufen': v['status'] == 'aktiv' && (_tp || geber),
      'darf_papier_aktivieren': entwurf && (person == Nutzer.verwaltung || _tp),
    };
  }

  Map<String, dynamic> get _kopf => {
        'darf_erteilen': person != Nutzer.mieter,
        'darf_erfassen_fuer_andere': person == Nutzer.verwaltung || _tp,
        'darf_vorlagen': person == Nutzer.ausschuss || _tp,
        'darf_versammlung_sehen': _sicht,
        'sicht': {'alle': _tp, 'stwegs': person == Nutzer.ausschuss || person == Nutzer.verwaltung ? [3] : <int>[], 'ohne_stweg': _tp},
      };

  List<Map<String, dynamic>> get _sichtbar => [
        for (final v in _vm)
          if (_sicht || _istMeine(v) || _fuerMich(v)) _zeile(v),
      ];

  Map<String, dynamic>? _finde(int id) => _vm.where((v) => v['id'] == id).firstOrNull;

  /// PDF fuer die Ansicht (erfundene Seite).
  Future<DateiDaten> pdf(Vollmacht v, {int? geber}) async {
    final d = pw.Document();
    d.addPage(pw.Page(
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('Vollmachtserklärung (Vorführung)', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 12),
        pw.Text('Dokument-Nr. ${v.nummer}'),
        pw.Text('${v.geber.map((g) => g.name).join(', ')} bevollmächtigt ${v.bevollmaechtigter}.'),
      ]),
    ));
    return DateiDaten(name: 'vollmacht-${v.nummer}.pdf', bytes: await d.save(), typ: 'application/pdf');
  }

  /// Statt des Datei-Transfers der Basis.
  Future<void> hochladen(String pfad, DateiDaten d) async {
    hochgeladen.add((pfad, d));
    final id = int.tryParse(RegExp(r'/api/vollmachten/(\d+)/').firstMatch(pfad)?.group(1) ?? '');
    final v = id == null ? null : _finde(id);
    if (v == null) return;
    for (final g in v['vollmachtgeber_liste'] as List) {
      if ((pfad.contains('als=admin') || g['email'] == email) && g['signed_at'] == null) {
        g['signatur_typ'] = 'papier';
        g['signed_at'] = '2026-11-28T10:00:00Z';
        g['papier_pdf_path'] = 'Vollmachten/neu.pdf';
      }
    }
    _nachziehen(v);
  }

  void _nachziehen(Map<String, dynamic> v) {
    final l = v['vollmachtgeber_liste'] as List;
    v['vg_signed'] = l.where((g) => g['signed_at'] != null).length;
    if (l.every((g) => g['signed_at'] != null) && v['status'] == 'entwurf') v['status'] = 'aktiv';
  }

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add((methode: methode, pfad: pfad, koerper: koerper));
    final z = erzwungen.remove('$methode $pfad');
    if (z != null) return z;
    final k = koerper is Map ? koerper.cast<String, dynamic>() : const <String, dynamic>{};
    final sauber = pfad.split('?').first;
    switch ('$methode $sauber') {
      case 'GET /api/auth/me':
        return (
          status: 200,
          json: {
            'user': {
              'id': 7,
              'username': 'erika.muster',
              'name': _name,
              'email': email,
              'role': 'user',
              'groups': person.gruppen,
              'permissions': {if (person == Nutzer.verwaltung || person == Nutzer.ausschuss || _tp) 'vollmachten': person == Nutzer.ausschuss ? 'read' : 'write'},
            },
          },
        );
      case 'GET /api/vollmachten':
        return (status: 200, json: {'vollmachten': _sichtbar, 'is_admin': _sicht, ..._kopf});
      case 'GET /api/vollmachten/neuigkeiten':
        return (status: 200, json: _neuigkeiten());
      case 'GET /api/vollmachten/templates':
        return (status: 200, json: {'templates': [for (final t in _vorlagen) {...t, 'darf_bearbeiten': _tp || (person == Nutzer.ausschuss && t['stweg'] == 3)}], 'can_edit': _tp});
      case 'POST /api/vollmachten/templates':
        _vorlagen.add({'id': _nr++, ...k});
        return (status: 200, json: {'ok': true});
      case 'GET /api/vollmachten/lookup/my-wohnungen':
        return (
          status: 200,
          json: {
            'wohnungen': person == Nutzer.mieter || person == Nutzer.verwaltung
                ? <Object>[]
                : [
                    {'id': 301, 'bezeichnung': '9.EG.1', 'stweg': 3},
                  ],
          },
        );
      case 'GET /api/vollmachten/lookup/my-kontakte':
        final rolle = Uri.parse(pfad).queryParameters['rolle'];
        final alle = [
          {'rolle': 'eigentuemer', 'name': 'Max Muster', 'email': 'max.muster@example.org', 'person_id': 12, 'wohnung_id': 301, 'wohnung_bezeichnung': '9.EG.1', 'stweg': 3},
          {'rolle': 'eigentuemer', 'name': 'Hans Beispiel', 'email': 'hans.beispiel@example.org', 'person_id': 13, 'wohnung_id': 302, 'wohnung_bezeichnung': '9.1OG.1', 'stweg': 3},
          {'rolle': 'mieter', 'name': 'Lea Probst', 'email': 'lea.probst@example.org', 'person_id': 14, 'wohnung_id': 303, 'wohnung_bezeichnung': '9.1OG.2', 'stweg': 3},
        ];
        return (status: 200, json: {'kontakte': [for (final c in alle) if (rolle == null || c['rolle'] == rolle) c]});
      case 'GET /api/vollmachten/lookup/verwaltungen':
        return (
          status: 200,
          json: {
            'verwaltungen': [
              {'id': 5, 'firma_name': 'Muster Immobilien AG', 'stweg': 3, 'email': 'info@muster-immobilien.example', 'telefon': '061 000 00 00'},
            ],
          },
        );
      case 'GET /api/vollmachten/lookup/personen':
        return (
          status: 200,
          json: {
            'personen': [
              {'id': 13, 'name': 'Hans Beispiel', 'email': 'hans.beispiel@example.org'},
            ],
          },
        );
      case 'GET /api/vollmachten/lookup/versammlungen':
        return (
          status: 200,
          json: {
            'versammlungen': [
              {'id': 11, 'stweg': 3, 'titel': 'Ordentliche Eigentümerversammlung 2026', 'start': '2026-12-10T17:30:00Z', 'ort': 'Mehrzweckraum Haus 9'},
              {'id': 12, 'stweg': 3, 'titel': 'Ausserordentliche Versammlung', 'start': '2027-03-18T17:30:00Z', 'ort': null},
            ],
          },
        );
      case 'POST /api/vollmachten':
        if (person == Nutzer.mieter) return (status: 403, json: {'error': 'Vollmachten für eine Wohnung erteilen nur ihre Eigentümer oder Wohnungs-Verwalter'});
        if ('${k['bevollmaechtigter_name']}'.trim().isEmpty) return (status: 400, json: {'error': 'Pflichtfelder: bevollmaechtigter_name', 'feld': 'bevollmaechtigter_name'});
        final id = _nr++;
        final geber = [for (final (i, g) in (k['vollmachtgeber'] as List).indexed) _geber(id * 10 + i, '${(g as Map)['name']}', '${g['email'] ?? ''}')];
        _vm.add(_v(id, 'NEU${id}XX', 'entwurf', geber, '${k['bevollmaechtigter_name']}',
            bvTyp: '${k['bevollmaechtigter_typ']}', art: '${k['art']}', termin: k['termin_id'] as int?, weisung: '${k['weisung'] ?? ''}'.isEmpty ? null : '${k['weisung']}',
            geltung: '${k['geltungsbereich']}', ab: '${k['gueltig_ab']}', bis: '${k['gueltig_bis'] ?? ''}'.isEmpty ? null : '${k['gueltig_bis']}'));
        return (status: 200, json: _zeile(_vm.last));
    }
    // Einzelabfragen und Aktionen: /api/vollmachten/<id>[/aktion]
    final m = RegExp(r'^/api/vollmachten/(\d+)(?:/(\w[\w-]*))?$').firstMatch(sauber);
    if (m != null) {
      final id = int.parse(m.group(1)!);
      final v = _finde(id);
      final aktion = m.group(2);
      if (v == null) return (status: 404, json: {'error': 'Nicht gefunden'});
      switch ('$methode ${aktion ?? ''}') {
        case 'GET ':
          return (status: 200, json: _zeile(v));
        case 'PUT ':
          v['bevollmaechtigter_name'] = k['bevollmaechtigter_name'] ?? v['bevollmaechtigter_name'];
          v['termin_id'] = k['termin_id'];
          return (status: 200, json: _zeile(v));
        case 'DELETE ':
          _vm.remove(v);
          return (status: 200, json: {'ok': true});
        case 'POST sign-bestaetigung':
          // wie api/lib/signaturbestaetigung.js: Karte der Person bzw. QR aus dem Konto
          final ok = (k['methode'] == 'karte' && k['uid'] == karteUid) || (k['methode'] == 'qr' && k['code'] == kontoQr);
          if (!ok) return (status: 403, json: {'error': 'Diese Karte gehört nicht zu deinem Konto oder ist gesperrt.'});
          return (status: 200, json: {'bestaetigung': 'rw_sigb_attrappe$id', 'gueltig_s': 120, 'methode': k['methode']});
        case 'POST sign-digital':
          if (!_zeile(v)['darf_signieren']) return (status: 403, json: {'error': 'Du bist nicht als Vollmachtgeber dieser Vollmacht eingetragen'});
          if (mitKarte && k['bestaetigung'] != 'rw_sigb_attrappe$id') {
            return (status: 403, json: {
              'error': 'Bitte vor dem Signieren deine Rosenweg-Karte erneut ans Telefon halten oder einen Anmelde-QR aus deinem Rosenweg-Konto scannen.',
              'fehler': 'karte_bestaetigen', 'karte_bestaetigung': true, 'reauth': !geteiltesTelefon,
            });
          }
          for (final g in v['vollmachtgeber_liste'] as List) {
            if (g['email'] == email && g['signed_at'] == null) {
              g['signatur_typ'] = 'digital';
              g['signed_at'] = '2026-11-28T10:00:00Z';
              g['signed_bestaetigung'] = mitKarte
                  ? 'Rosenweg-Karte 4F2A9C erneut vorgelegt am 28.11.2026 um 10:59 Uhr (angemeldet am geteilten Telefon 2098)'
                  : 'Rosenweg-Konto, frisch angemeldet in der App am 28.11.2026 um 10:59 Uhr';
            }
          }
          _nachziehen(v);
          final offen = (v['vollmachtgeber_liste'] as List).where((g) => g['signed_at'] == null).length;
          return (status: 200, json: {..._zeile(v), 'signed_by_me': true, 'all_signed': offen == 0, 'signatures_remaining': offen});
        case 'POST revoke':
          v['status'] = 'widerrufen';
          v['widerrufen_am'] = '2026-11-28T10:00:00Z';
          v['widerrufen_grund'] = k['grund'];
          return (status: 200, json: _zeile(v));
        case 'POST activate-paper':
          v['status'] = 'aktiv';
          return (status: 200, json: _zeile(v));
        case 'POST verify-ai':
          if (k['bestaetigt_extern'] != true) return (status: 400, json: {'error': 'Bitte bestätigen', 'bestaetigung_noetig': true});
          return (
            status: 200,
            json: {
              'hash_gefunden': true,
              'alle_namen_gefunden': true,
              'fehlende_namen': <String>[],
              'unterschriften_indikatoren': 1,
              'auffaelligkeiten': ['Die Unterschrift ist gut lesbar.'],
              'gesamtbewertung': 'ok',
              'kommentar': 'Dokument-Nr. und Name stimmen; eine Unterschrift erkannt.',
            },
          );
      }
    }
    final vm = RegExp(r'^/api/vollmachten/versammlung/(\d+)$').firstMatch(sauber);
    if (vm != null && methode == 'GET') {
      final id = int.parse(vm.group(1)!);
      if (!_sicht) return (status: 403, json: {'error': 'Die Vertretungen dieser Versammlung sehen nur Verwaltung, Ausschuss, Technik und Präsident'});
      return (
        status: 200,
        json: {
          'versammlung': {'id': id, 'stweg': 3, 'titel': id == 11 ? 'Ordentliche Eigentümerversammlung 2026' : 'Ausserordentliche Versammlung', 'start': id == 11 ? '2026-12-10T17:30:00Z' : '2027-03-18T17:30:00Z', 'ort': null},
          'vertretungen': [
            {
              'id': 6,
              'doc_hash': 'HJ3K6P9S',
              'art': 'generell',
              'bezug': 'versammlung',
              'bevollmaechtigter_name': 'Muster Immobilien AG',
              'bevollmaechtigter_typ': 'verwaltung',
              'vollmachtgeber': ['Peter Probe'],
              'wohnungen': [
                {'bezeichnung': '9.1OG.2', 'wertquote_zaehler': 95, 'wertquote_nenner': 1000},
              ],
              'wertquote_anteil': 0.095,
            },
            {
              'id': 1,
              'doc_hash': 'KX4M8R2T',
              'art': 'generell',
              'bezug': 'allgemein',
              'bevollmaechtigter_name': 'Hans Beispiel',
              'bevollmaechtigter_typ': 'eigentuemer',
              'vollmachtgeber': ['Erika Muster'],
              'wohnungen': [
                {'bezeichnung': '9.EG.1', 'wertquote_zaehler': 110, 'wertquote_nenner': 1000},
              ],
              'wertquote_anteil': 0.11,
            },
          ],
          'offen': [
            {'id': 2, 'bevollmaechtigter_name': 'Muster Immobilien AG', 'vollmachtgeber': ['Erika Muster', 'Max Muster'], 'unterschrieben': 1, 'von': 2},
          ],
          'summe_wertquote_anteil': 0.205,
        },
      );
    }
    return (status: 404, json: {'error': 'Nicht gefunden: $methode $pfad'});
  }

  /// Neuigkeiten wie der Server sie aus dem Stand rechnet (vereinfacht).
  Map<String, dynamic> _neuigkeiten() {
    final z = [for (final v in _vm) _zeile(v)];
    Map<String, dynamic> kurz(Map<String, dynamic> v, {String? von}) =>
        {'id': v['id'], 'doc_hash': v['doc_hash'], 'stweg': v['stweg'], 'von': v['vollmachtgeber_name'], 'bevollmaechtigter': v['bevollmaechtigter_name']};
    return {
      'unterschreiben': [
        for (final v in z)
          if (v['status'] == 'entwurf' && v['ich_geber'] == true && v['ich_unterschrieben'] != true && v['created_by_user_email'] != email) kurz(v),
      ],
      'aktiv': [
        for (final v in z)
          if (v['status'] == 'aktiv' && v['ich_bevollmaechtigter'] == true) kurz(v),
      ],
      'widerrufen': [
        for (final v in z)
          if (v['status'] == 'widerrufen' && (v['ich_geber'] == true || v['ich_bevollmaechtigter'] == true)) kurz(v),
      ],
      'neu_aktiv': <Object>[],
      'laeuft_ab': <Object>[],
      'versammlungen': [
        if (_eigentuemer)
          {
            'termin_id': 11,
            'titel': 'Ordentliche Eigentümerversammlung 2026',
            'start': '2026-12-10T17:30:00Z',
            'stweg': 3,
            'tage': 12,
            'vertreten': z.any((v) => v['ich_geber'] == true && v['status'] == 'aktiv' && (v['termin_id'] == null || v['termin_id'] == 11)),
            'offen': [
              for (final v in z)
                if (v['ich_geber'] == true && v['status'] == 'entwurf' && v['ich_unterschrieben'] != true && (v['termin_id'] == null || v['termin_id'] == 11)) v['id'],
            ],
          },
      ],
    };
  }
}
