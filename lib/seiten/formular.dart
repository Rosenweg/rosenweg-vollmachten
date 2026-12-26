// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../vollmachten.dart';
import 'vollmacht.dart';

/// Neue Vollmacht erfassen oder einen Entwurf bearbeiten.
///
/// Nur wer sie erteilen darf (Eigentuemer, Wohnungs-Verwalter, Verwaltung mit
/// Recht, Technik, Praesident) kommt hierher; der Server prueft es bei jedem
/// Speichern nochmals. Speichern legt einen Entwurf an: gueltig wird die
/// Vollmacht erst, wenn alle Vollmachtgeber unterschrieben haben.
///
/// [versammlungId]: Vorbelegung aus der Erinnerung („Versammlung in 3 Tagen“).
class FormularSeite extends StatefulWidget {
  const FormularSeite({super.key, required this.daten, this.vorhanden, this.versammlungId});
  final VollmachtDaten daten;
  final Vollmacht? vorhanden;
  final int? versammlungId;

  @override
  State<FormularSeite> createState() => _FormularSeiteState();
}

enum _Wer { kontakt, suche, verwaltung, extern }

class _FormularSeiteState extends State<FormularSeite> {
  final _steuerung = FormularSteuerung();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _telefon = TextEditingController();
  final _adresse = TextEditingController();
  final _umfang = TextEditingController();
  final _weisung = TextEditingController();

  List<MeineWohnung> _wohnungen = const [];
  List<Vorlage> _vorlagen = const [];
  List<Versammlung> _versammlungen = const [];
  Object? _ladefehler;
  bool _bereit = false;

  /// `w<Id>` (Wohnung) oder `s<Nr>` (ganze STWEG).
  String? _objekt;
  final _geber = <Geber>[];
  _Wer _wer = _Wer.kontakt;
  String _bvTyp = 'extern';
  int? _bvPersonId;
  int? _bvVerwaltungId;
  String _art = 'spezifisch';
  DateTime _ab = DateTime.now();
  DateTime? _bis;
  int? _versammlungId;

  Vollmacht? get _alt => widget.vorhanden;
  VollmachtApi get _api => widget.daten.api;

  /// STWEG des gewaehlten Objekts.
  int? get _stweg {
    final o = _objekt;
    if (o == null) return null;
    if (o.startsWith('s')) return int.tryParse(o.substring(1));
    final id = int.tryParse(o.substring(1));
    return _wohnungen.where((w) => w.id == id).firstOrNull?.stweg ?? _alt?.stweg;
  }

  @override
  void initState() {
    super.initState();
    _starten();
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _telefon, _adresse, _umfang, _weisung]) {
      c.dispose();
    }
    _steuerung.dispose();
    super.dispose();
  }

  Future<void> _starten() async {
    await Future<void>.delayed(Duration.zero); // nicht mitten im Bauen (die Rechte melden sich bei den Widgets)
    final alt = _alt;
    final rechte = widget.daten.sitzung.rechte;
    if (rechte.stand == null) {
      try {
        await rechte.laden();
      } catch (_) {} // Name und E-Mail kommen sonst von der Anmeldung; der Server nimmt den Namen aus dem Konto
    }
    final stand = rechte.stand;
    try {
      final r = await Future.wait([_api.meineWohnungen(), _api.vorlagen()]);
      _wohnungen = r[0] as List<MeineWohnung>;
      _vorlagen = r[1] as List<Vorlage>;
    } catch (e) {
      _ladefehler = e;
    }
    if (alt != null) {
      _objekt = alt.wohnungId != null ? 'w${alt.wohnungId}' : (alt.stweg != null ? 's${alt.stweg}' : null);
      _geber.addAll(alt.geber);
      _art = alt.art;
      _ab = alt.gueltigAb ?? _ab;
      _bis = alt.gueltigBis;
      _bvTyp = alt.bvTyp;
      _bvPersonId = alt.bvPersonId;
      _bvVerwaltungId = alt.bvVerwaltungId;
      _wer = alt.bvVerwaltungId != null ? _Wer.verwaltung : (alt.bvPersonId != null ? _Wer.suche : _Wer.extern);
      _name.text = alt.verwaltungFirma ?? alt.bevollmaechtigter;
      _email.text = alt.bvEmail ?? '';
      _telefon.text = alt.bvTelefon ?? '';
      _adresse.text = alt.bvAdresse ?? '';
      _umfang.text = alt.geltungsbereich ?? '';
      _weisung.text = alt.weisung ?? '';
      _versammlungId = alt.terminId;
    } else {
      // Ich selbst als erster Vollmachtgeber (Name kommt auf dem Server aus dem Konto)
      _geber.add(Geber(name: stand?.name ?? widget.daten.sitzung.name ?? '', email: stand?.email ?? widget.daten.sitzung.stand.email));
      if (_wohnungen.length == 1) _objekt = 'w${_wohnungen.first.id}';
      _versammlungId = widget.versammlungId;
    }
    await _versammlungenLaden();
    if (mounted) setState(() => _bereit = true);
  }

  Future<void> _versammlungenLaden() async {
    final n = _stweg;
    if (n == null) {
      _versammlungen = const [];
      return;
    }
    try {
      _versammlungen = await _api.versammlungen(n);
    } catch (_) {
      _versammlungen = const []; // ohne Versammlungen geht die Vollmacht trotzdem
    }
    if (_versammlungId != null && !_versammlungen.any((v) => v.id == _versammlungId)) {
      // Versammlung passt nicht (mehr) zur STWEG – nur behalten, wenn sie schon gespeichert war
      if (_alt?.terminId != _versammlungId) _versammlungId = null;
    }
  }

  Map<String, String> get _objekte {
    final k = widget.daten.kopf;
    final stwegs = {for (final w in _wohnungen) if (w.stweg != null) w.stweg!};
    if (k.fuerAndere) stwegs.addAll(k.alle ? [for (var i = 1; i <= 8; i++) i] : k.stwegs);
    return {
      for (final w in _wohnungen) 'w${w.id}': 'Wohnung ${w.text}',
      for (final n in (stwegs.toList()..sort())) 's$n': 'Alle Wohnungen der ${stwegText(n)}',
      if (_alt != null && _objekt != null && !_objekt!.startsWith('s') && !_wohnungen.any((w) => 'w${w.id}' == _objekt)) _objekt!: 'Wohnung ${_alt!.wohnung ?? _alt!.wohnungId}',
    };
  }

  Future<void> _kontaktWaehlen() async {
    try {
      final alle = await _api.kontakte();
      if (!mounted) return;
      final k = await auswahlSuchen<Kontakt>(
        context,
        titel: 'Person aus der Objektverwaltung',
        suchen: (q) async => [for (final x in alle) if (x.name.toLowerCase().contains(q.toLowerCase()) || (x.email ?? '').toLowerCase().contains(q.toLowerCase())) x],
        text: (k) => k.name,
        untertitel: (k) => '${k.rolleText} · ${k.email ?? 'ohne E-Mail'} · ${k.wohnung ?? ''}',
        suchHinweis: 'Name oder E-Mail',
      );
      if (k == null) return;
      setState(() {
        _name.text = k.name;
        _email.text = k.email ?? '';
        _telefon.text = k.telefon ?? '';
        _adresse.text = k.adresse ?? '';
        _bvTyp = k.bvTyp;
        _bvPersonId = k.personId;
        _bvVerwaltungId = null;
        if (_objekt == null && k.wohnungId != null && _wohnungen.any((w) => w.id == k.wohnungId)) {
          _objekt = 'w${k.wohnungId}';
          _versammlungenLaden().then((_) => mounted ? setState(() {}) : null);
        }
      });
      _steuerung.markieren();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _personSuchen() async {
    final p = await auswahlSuchen<Person>(
      context,
      titel: 'Person suchen',
      suchen: (q) => q.trim().length < 2 ? Future.value(const <Person>[]) : _api.personen(q.trim()),
      text: (p) => p.name,
      untertitel: (p) => p.email,
      suchHinweis: 'Mindestens 2 Buchstaben',
    );
    if (p == null) return;
    setState(() {
      _name.text = p.name;
      _email.text = p.email ?? '';
      _bvPersonId = p.id;
      _bvTyp = 'extern';
      _bvVerwaltungId = null;
    });
    _steuerung.markieren();
  }

  Future<void> _verwaltungWaehlen() async {
    try {
      final alle = await _api.verwaltungen();
      if (!mounted) return;
      final n = _stweg;
      final passend = [for (final v in alle) if (n == null || v.stweg == null || v.stweg == n) v];
      final v = await auswahlSuchen<Verwaltung>(
        context,
        titel: 'Verwaltung',
        suchen: (q) async => [for (final x in passend) if (x.firma.toLowerCase().contains(q.toLowerCase())) x],
        text: (v) => v.firma,
        untertitel: (v) => [if (v.stweg != null) stwegText(v.stweg), if (v.email != null) v.email!].join(' · '),
        suchHinweis: 'Firma',
      );
      if (v == null) return;
      setState(() {
        _name.text = v.firma;
        _email.text = v.email ?? '';
        _telefon.text = v.telefon ?? '';
        _adresse.text = v.adresse ?? '';
        _bvTyp = 'verwaltung';
        _bvVerwaltungId = v.id;
        _bvPersonId = null;
      });
      _steuerung.markieren();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  Future<void> _geberHinzu() async {
    final wahl = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.group_add_outlined), title: const Text('Miteigentümer aus der Objektverwaltung'), onTap: () => Navigator.pop(c, 'kontakt')),
          ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Von Hand eintragen'), onTap: () => Navigator.pop(c, 'hand')),
        ]),
      ),
    );
    if (wahl == null || !mounted) return;
    Geber? g;
    if (wahl == 'kontakt') {
      try {
        final alle = await _api.kontakte(rolle: 'eigentuemer');
        if (!mounted) return;
        final k = await auswahlSuchen<Kontakt>(
          context,
          titel: 'Miteigentümer',
          suchen: (q) async => [for (final x in alle) if (x.name.toLowerCase().contains(q.toLowerCase())) x],
          text: (k) => k.name,
          untertitel: (k) => '${k.email ?? 'ohne E-Mail'} · ${k.wohnung ?? ''}',
          suchHinweis: 'Name',
        );
        if (k != null) g = Geber(name: k.name, email: k.email, adresse: k.adresse, personId: k.personId);
      } catch (e) {
        if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
      }
    } else {
      g = await _geberVonHand();
    }
    if (g == null) return;
    if (_geber.any((x) => g!.email != null && x.email?.toLowerCase() == g.email!.toLowerCase())) {
      if (mounted) zeigeMeldung(context, '${g.name} steht schon in der Liste.');
      return;
    }
    setState(() => _geber.add(g!));
    _steuerung.markieren();
  }

  Future<Geber?> _geberVonHand([Geber? alt]) async {
    final n = TextEditingController(text: alt?.name);
    final m = TextEditingController(text: alt?.email);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Vollmachtgeber'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Name *'), autofocus: true),
          const SizedBox(height: 8),
          TextField(
            controller: m,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-Mail', helperText: 'Ohne E-Mail kann die Person nur auf Papier unterschreiben.', helperMaxLines: 3),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Übernehmen')),
        ],
      ),
    );
    final name = n.text.trim();
    final mail = m.text.trim();
    n.dispose();
    m.dispose();
    if (ok != true || name.isEmpty) return null;
    return Geber(name: name, email: mail.isEmpty ? null : mail, adresse: alt?.adresse, personId: alt?.personId);
  }

  void _vorlageUebernehmen(Vorlage v) {
    setState(() {
      _umfang.text = v.geltungsbereich;
      _art = v.art;
    });
    _steuerung.markieren();
  }

  Future<void> _speichern() async {
    final e = VollmachtEntwurf(
      geber: _geber,
      bvTyp: _bvTyp,
      bvName: _name.text.trim(),
      bvEmail: _email.text.trim().isEmpty ? null : _email.text.trim(),
      bvTelefon: _telefon.text.trim().isEmpty ? null : _telefon.text.trim(),
      bvAdresse: _adresse.text.trim().isEmpty ? null : _adresse.text.trim(),
      bvPersonId: _bvPersonId,
      bvVerwaltungId: _bvVerwaltungId,
      art: _art,
      geltungsbereich: _umfang.text.trim().isEmpty ? null : _umfang.text.trim(),
      wohnungId: _objekt != null && _objekt!.startsWith('w') ? int.tryParse(_objekt!.substring(1)) : null,
      stweg: _objekt != null && _objekt!.startsWith('s') ? int.tryParse(_objekt!.substring(1)) : _stweg,
      gueltigAb: _ab,
      gueltigBis: _bis,
      terminId: _versammlungId,
      weisung: _weisung.text.trim().isEmpty ? null : _weisung.text.trim(),
    );
    final v = _alt == null ? await _api.anlegen(e) : await _api.aendern(_alt!.id, e);
    await widget.daten.laden();
    if (!mounted) return;
    if (_alt == null) {
      // Gleich zur Vollmacht: dort wird unterschrieben
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => VollmachtSeite(daten: widget.daten, id: v.id)));
      zeigeMeldung(context, 'Entwurf gespeichert. Gültig wird die Vollmacht, wenn alle Vollmachtgeber unterschrieben haben.');
    } else {
      Navigator.of(context).pop(true);
      zeigeMeldung(context, 'Gespeichert.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(_alt == null ? 'Neue Vollmacht' : 'Vollmacht bearbeiten')),
      body: !_bereit
          ? (_ladefehler != null ? FehlerAnzeige(text: fehlerText(_ladefehler!)) : const LadeAnzeige())
          : RosenwegInhalt(
              child: RosenwegFormular(
                steuerung: _steuerung,
                speichernText: 'Entwurf speichern',
                gespeichertText: null,
                speichern: _speichern,
                felder: [
                  if (_ladefehler != null) Hinweis('Wohnungen und Vorlagen liessen sich nicht laden: ${fehlerText(_ladefehler!)}', art: HinweisArt.warnung),
                  Text('Wofür', style: t.titleMedium),
                  AuswahlFeld<String>(
                    name: 'wohnung_id',
                    titel: 'Wohnung oder STWEG',
                    pflicht: true,
                    wert: _objekte.containsKey(_objekt) ? _objekt : null,
                    optionen: _objekte,
                    hinweis: _objekte.isEmpty ? 'Vollmachten erteilen Eigentümer für ihre Wohnung.' : null,
                    geaendert: (v) async {
                      setState(() => _objekt = v);
                      await _versammlungenLaden();
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 4),
                  Text('Vollmachtgeber', style: t.titleMedium),
                  for (final (i, g) in _geber.indexed)
                    Card.outlined(
                      child: ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(g.name.isEmpty ? 'Sie' : g.name),
                        subtitle: Text(g.email ?? 'ohne E-Mail – nur Papier'),
                        trailing: _geber.length > 1
                            ? IconButton(tooltip: 'Entfernen', icon: const Icon(Icons.close), onPressed: () => setState(() => _geber.removeAt(i)))
                            : null,
                        onTap: i == 0 && _alt == null && !widget.daten.kopf.fuerAndere
                            ? null
                            : () async {
                                final n = await _geberVonHand(g);
                                if (n != null) setState(() => _geber[i] = n);
                              },
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(onPressed: _geberHinzu, icon: const Icon(Icons.add), label: const Text('Miteigentümer hinzufügen')),
                  ),
                  if (_geber.length > 1)
                    const Hinweis('Bei Miteigentum muss jeder Vollmachtgeber selbst unterschreiben. Erst dann gilt die Vollmacht.'),
                  const SizedBox(height: 4),
                  Text('Bevollmächtigt', style: t.titleMedium),
                  AuswahlFeld<_Wer>(
                    titel: 'Wen bevollmächtigen Sie?',
                    wert: _wer,
                    optionen: const {
                      _Wer.kontakt: 'Person aus der Objektverwaltung',
                      _Wer.suche: 'Person suchen',
                      _Wer.verwaltung: 'Verwaltung',
                      _Wer.extern: 'Externe Person (von Hand)',
                    },
                    geaendert: (w) => setState(() {
                      _wer = w ?? _wer;
                      if (_wer == _Wer.extern) {
                        _bvTyp = 'extern';
                        _bvPersonId = null;
                        _bvVerwaltungId = null;
                      }
                    }),
                  ),
                  if (_wer != _Wer.extern)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: switch (_wer) { _Wer.kontakt => _kontaktWaehlen, _Wer.suche => _personSuchen, _ => _verwaltungWaehlen },
                        icon: Icon(_wer == _Wer.verwaltung ? Icons.business : Icons.search),
                        label: Text(switch (_wer) { _Wer.kontakt => 'Kontakt wählen', _Wer.suche => 'Person suchen', _ => 'Verwaltung wählen' }),
                      ),
                    ),
                  TextFeld(name: 'bevollmaechtigter_name', titel: 'Name', controller: _name, pflicht: true),
                  TextFeld(name: 'bevollmaechtigter_email', titel: 'E-Mail', controller: _email, tastatur: TextInputType.emailAddress, pruefen: Pruefen.email),
                  TextFeld(name: 'bevollmaechtigter_telefon', titel: 'Telefon', controller: _telefon, tastatur: TextInputType.phone),
                  TextFeld(name: 'bevollmaechtigter_adresse', titel: 'Adresse', controller: _adresse, zeilen: 2),
                  const SizedBox(height: 4),
                  Text('Umfang', style: t.titleMedium),
                  AuswahlFeld<String>(
                    name: 'art',
                    titel: 'Art',
                    pflicht: true,
                    wert: _art,
                    optionen: artenText,
                    hinweis: switch (_art) {
                      'generell' => 'Gilt für alles, was im Umfang steht (z. B. Vertretung an Versammlungen).',
                      'spezifisch' => 'Für ein einzelnes Geschäft, z. B. eine bestimmte Versammlung.',
                      _ => 'Nur Auskünfte einholen (Datenschutz), keine Vertretung.',
                    },
                    geaendert: (v) => setState(() => _art = v ?? _art),
                  ),
                  if (_vorlagen.isNotEmpty)
                    AuswahlFeld<Vorlage>(
                      titel: 'Vorlage übernehmen',
                      optionen: {for (final v in _vorlagen) v: '${v.titel}${v.stweg != null ? ' (${stwegText(v.stweg)})' : ''}'},
                      geaendert: (v) {
                        if (v != null) _vorlageUebernehmen(v);
                      },
                    ),
                  TextFeld(
                    name: 'geltungsbereich',
                    titel: 'Was darf die Person tun?',
                    controller: _umfang,
                    zeilen: 4,
                    hinweis: 'z. B. „an der Versammlung teilnehmen und abstimmen“',
                  ),
                  Row(children: [
                    Expanded(
                      child: DatumFeld(name: 'gueltig_ab', titel: 'Gültig ab', pflicht: true, wert: _ab, geaendert: (d) => setState(() => _ab = d ?? _ab)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DatumFeld(
                        name: 'gueltig_bis',
                        titel: 'Gültig bis',
                        wert: _bis,
                        hinweis: 'Leer = bis auf Widerruf',
                        erstes: _ab,
                        geaendert: (d) => setState(() => _bis = d),
                      ),
                    ),
                  ]),
                  if (_bis != null)
                    Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _bis = null), child: const Text('Bis auf Widerruf'))),
                  const SizedBox(height: 4),
                  Text('Versammlung (freiwillig)', style: t.titleMedium),
                  if (_objekt == null)
                    const Hinweis('Wählen Sie zuerst die Wohnung, dann können Sie eine Versammlung angeben.')
                  else if (_versammlungen.isEmpty && _versammlungId == null)
                    const Hinweis('Für diese STWEG steht keine bevorstehende Versammlung im Kalender. Die Vollmacht gilt dann für jede Versammlung im angegebenen Zeitraum.')
                  else ...[
                    AuswahlFeld<int>(
                      name: 'termin_id',
                      titel: 'Für diese Versammlung',
                      wert: _versammlungen.any((v) => v.id == _versammlungId) || _alt?.terminId == _versammlungId ? _versammlungId : null,
                      optionen: {
                        for (final v in _versammlungen) v.id: v.text,
                        if (_alt?.terminId != null && !_versammlungen.any((v) => v.id == _alt!.terminId)) _alt!.terminId!: _alt!.versammlung,
                      },
                      hinweis: 'Ohne Auswahl gilt die Vollmacht für jede Versammlung.',
                      geaendert: (v) => setState(() => _versammlungId = v),
                    ),
                    if (_versammlungId != null) ...[
                      Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _versammlungId = null), child: const Text('Keine bestimmte Versammlung'))),
                      TextFeld(
                        name: 'weisung',
                        titel: 'Weisung (freiwillig)',
                        controller: _weisung,
                        zeilen: 3,
                        hinweis: 'Wie soll abgestimmt werden? Steht auf der Vollmacht.',
                        pruefen: Pruefen.hoechstens(4000),
                      ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}
