import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'session.dart';

class Notif {
  final String texte;
  final DateTime date;
  bool lue;
  Notif(this.texte, this.date, {this.lue = false});

  Map<String, dynamic> toJson() =>
      {'texte': texte, 'date': date.toIso8601String(), 'lue': lue};

  factory Notif.fromJson(Map<String, dynamic> j) =>
      Notif(j['texte'], DateTime.parse(j['date']), lue: j['lue'] == true);
}

class Notifications {
  static final ValueNotifier<List<Notif>> liste = ValueNotifier([]);

  // une liste par livreur
  static String get _cle => 'notifs_${Session.livreur?.id ?? 0}';

  static Future<void> charger() async {
    final p = await SharedPreferences.getInstance();
    final brut = p.getString(_cle);
    liste.value = brut == null
        ? []
        : (jsonDecode(brut) as List)
            .map((e) => Notif.fromJson(e as Map<String, dynamic>))
            .toList();
  }

  static Future<void> _sauver() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _cle, jsonEncode(liste.value.map((n) => n.toJson()).toList()));
  }

  static Future<void> ajouter(String texte) async {
    liste.value = [Notif(texte, DateTime.now()), ...liste.value].take(50).toList();
    await _sauver();
  }

  static Future<void> toutLire() async {
    for (final n in liste.value) {
      n.lue = true;
    }
    liste.value = List.of(liste.value);
    await _sauver();
  }

  static Future<void> vider() async {
    liste.value = [];
    await _sauver();
  }
}