import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/livreur.dart';

class Session {
  static String? token;
  static Livreur? livreur;

  static bool get connecte => token != null && livreur != null;

  static Future<void> charger() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token');
    final brut = prefs.getString('livreur');
    livreur = brut == null ? null : Livreur.fromJson(jsonDecode(brut));
  }

  static Future<void> enregistrer(String t, Livreur l) async {
    token = t;
    livreur = l;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', t);
    await prefs.setString('livreur', jsonEncode(l.toJson()));
  }

  static Future<void> effacer() async {
    token = null;
    livreur = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('livreur');
  }

  // Déconnecte et revient à l'écran de login
  static Future<void> deconnecter(BuildContext context) async {
    await effacer();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }
}
