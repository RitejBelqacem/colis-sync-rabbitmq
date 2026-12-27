import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../services/session.dart';

class NotesChat extends StatefulWidget {
  final String chemin;
  const NotesChat({super.key, required this.chemin});

  @override
  State<NotesChat> createState() => _NotesChatState();
}

class _NotesChatState extends State<NotesChat> {
  final _saisie = TextEditingController();
  final _defil = ScrollController();
  List<Map<String, dynamic>> _notes = [];
  Timer? _timer;
  bool _envoi = false;
  bool _premier = true;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${Session.token}',
  };
  Uri get _url => Uri.parse('$baseUrl${widget.chemin}');

  @override
  void initState() {
    super.initState();
    _charger();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _charger());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saisie.dispose();
    _defil.dispose();
    super.dispose();
  }

  // ----- Dates -----
  DateTime _date(dynamic v) {
    final d = DateTime.tryParse(v.toString()) ?? DateTime.now();
    return d.isUtc ? d.toLocal() : d;
  }

  String _heure(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _jour(DateTime d) {
    final now = DateTime.now();
    final diff = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (diff == 0) return "Aujourd'hui";
    if (diff == 1) return 'Hier';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  // ----- Défilement -----
  void _versLeBas({bool doux = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_defil.hasClients) return;
      final bas = _defil.position.maxScrollExtent;
      if (doux) {
        _defil.animateTo(
          bas,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _defil.jumpTo(bas);
      }
    });
  }

  // ----- Réseau -----
  Future<void> _charger() async {
    try {
      final r = await http.get(_url, headers: _headers);
      if (r.statusCode != 200 || !mounted) return;
      final data = (jsonDecode(r.body) as List).cast<Map<String, dynamic>>();
      if (data.length != _notes.length || _premier) {
        final premier = _premier;
        setState(() {
          _notes = data;
          _premier = false;
        });
        _versLeBas(doux: !premier);
      }
    } catch (_) {}
  }

  Future<void> _envoyer() async {
    final t = _saisie.text.trim();
    if (t.isEmpty || _envoi) return;
    setState(() => _envoi = true);
    try {
      final r = await http.post(
        _url,
        headers: _headers,
        body: jsonEncode({'texte': t}),
      );
      if (r.statusCode == 201) {
        _saisie.clear();
        await _charger();
      } else if (mounted) {
        final msg = (jsonDecode(r.body)['erreur'] ?? 'Erreur').toString();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('API injoignable')));
      }
    }
    if (mounted) setState(() => _envoi = false);
  }

  // ----- Éléments d'affichage -----
  Widget _separateur(String texte) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          texte,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
        ),
      ),
    ),
  );

  Widget _bulle(Map<String, dynamic> n) {
    final moi = n['auteur'] == 'MOBILE';
    final heure = _heure(_date(n['cree_le']));
    const r = Radius.circular(18);
    const petit = Radius.circular(4);
    return Align(
      alignment: moi ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.fromLTRB(14, 8, 12, 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: moi ? Colors.teal.shade600 : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: r,
            topRight: r,
            bottomLeft: moi ? r : petit,
            bottomRight: moi ? petit : r,
          ),
          boxShadow: [
            if (!moi)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                n['texte'].toString(),
                style: TextStyle(
                  fontSize: 15.5,
                  color: moi ? Colors.white : Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              heure,
              style: TextStyle(
                fontSize: 11,
                color: moi ? Colors.white70 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vide() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.forum_outlined, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'Aucun message pour le moment',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Écrivez au gestionnaire en bas de l’écran.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    ),
  );

  Widget _barreSaisie() => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _saisie,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Écrire un message…',
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _saisie,
            builder: (_, v, __) {
              final actif = v.text.trim().isNotEmpty && !_envoi;
              return CircleAvatar(
                radius: 24,
                backgroundColor: actif
                    ? Colors.teal.shade600
                    : Colors.grey.shade400,
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white, size: 20),
                  onPressed: actif ? _envoyer : null,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey.shade100,
      child: Column(
        children: [
          Expanded(
            child: _notes.isEmpty
                ? _vide()
                : ListView.builder(
                    controller: _defil,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    itemCount: _notes.length,
                    itemBuilder: (_, i) {
                      final d = _date(_notes[i]['cree_le']);
                      final nouveauJour =
                          i == 0 ||
                          _jour(_date(_notes[i - 1]['cree_le'])) != _jour(d);
                      return Column(
                        children: [
                          if (nouveauJour) _separateur(_jour(d)),
                          _bulle(_notes[i]),
                        ],
                      );
                    },
                  ),
          ),
          _barreSaisie(),
        ],
      ),
    );
  }
}
