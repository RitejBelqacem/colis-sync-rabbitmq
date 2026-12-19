import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/livreur.dart';
import '../models/mission.dart';
import 'session.dart';

// Le jeton est absent ou expiré : il faut se reconnecter
class NonAuthentifie implements Exception {}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

class Api {
  static Map<String, String> _entetes() => {
    'Content-Type': 'application/json',
    if (Session.token != null) 'Authorization': 'Bearer ${Session.token}',
  };

  static String _message(http.Response r) {
    try {
      final j = jsonDecode(r.body);
      if (j is Map && j['erreur'] != null) return j['erreur'].toString();
    } catch (_) {}
    return 'Erreur ${r.statusCode}';
  }

  static Never _echec(http.Response r) {
    if (r.statusCode == 401) throw NonAuthentifie();
    throw ApiException(_message(r));
  }

  static Future<void> login(String login, String motDePasse) async {
    final r = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: _entetes(),
      body: jsonEncode({'login': login, 'motDePasse': motDePasse}),
    );
    if (r.statusCode != 200) throw ApiException(_message(r));
    final j = jsonDecode(r.body);
    await Session.enregistrer(j['token'], Livreur.fromJson(j['livreur']));
  }

  static Future<List<Mission>> missions() async {
    final r = await http.get(
      Uri.parse('$baseUrl/api/missions'),
      headers: _entetes(),
    );
    if (r.statusCode != 200) _echec(r);
    final liste = jsonDecode(r.body) as List;
    return liste.map((e) => Mission.fromJson(e)).toList();
  }

  static Future<void> changerStatut(
    int id,
    String statut, {
    String? motif,
    String? remarque,
  }) async {
    final r = await http.put(
      Uri.parse('$baseUrl/api/missions/$id/statut'),
      headers: _entetes(),
      body: jsonEncode({
        'statut': statut,
        'motif_echec': motif,
        'remarque_client': remarque,
      }),
    );
    if (r.statusCode != 200) _echec(r);
  }

  static Future<void> creer(Map<String, dynamic> corps) async {
    final r = await http.post(
      Uri.parse('$baseUrl/api/missions'),
      headers: _entetes(),
      body: jsonEncode(corps),
    );
    if (r.statusCode != 201) _echec(r);
  }

  static Future<void> supprimer(int id) async {
    final r = await http.delete(
      Uri.parse('$baseUrl/api/missions/$id'),
      headers: _entetes(),
    );
    if (r.statusCode != 204) _echec(r);
  }
}
