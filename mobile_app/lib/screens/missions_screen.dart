import 'dart:async';

import 'package:flutter/material.dart';

import '../services/notifications.dart';
import 'notifications_screen.dart';
import 'chat_screen.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/mission.dart';
import '../services/api.dart';
import '../services/session.dart';
import '../utils/statut.dart';
import '../widgets/compteur_card.dart';
import 'mission_detail_screen.dart';

class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  List<Mission> missions = [];
  String? erreur;
  bool chargement = true;
  Timer? timer;
  String?
  filtreActif; // null = tout afficher, ou 'En cours', 'Livrés', 'Échecs'
  String recherche = '';

  Set<int> _idsConnus = {};
  bool _premierChargement = true;
  int? _nbMessagesAdmin;

  Future<void> _verifierMessages() async {
    try {
      final r = await http.get(
        Uri.parse('$baseUrl/api/chat'),
        headers: {'Authorization': 'Bearer ${Session.token}'},
      );
      if (r.statusCode != 200 || !mounted) return;
      final nb = (jsonDecode(r.body) as List)
          .where((m) => m['auteur'] == 'LOGISTIQUE')
          .length;
      if (_nbMessagesAdmin != null && nb > _nbMessagesAdmin!) {
        Notifications.ajouter('Nouveau message du gestionnaire');
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              backgroundColor: Colors.teal,
              content: Text('Nouveau message du gestionnaire'),
            ),
          );
      }
      _nbMessagesAdmin = nb;
    } catch (_) {}
  }

  void _detecterNouvelles(List<Mission> liste) {
    if (!_premierChargement && mounted) {
      final nouvelles = liste.where((m) => !_idsConnus.contains(m.id)).toList();
      if (nouvelles.isNotEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: Colors.teal,
              duration: const Duration(seconds: 6),
              content: Text(
                nouvelles.length == 1
                    ? 'Nouvelle mission : ${nouvelles.first.reference}'
                    : '${nouvelles.length} nouvelles missions',
              ),
            ),
          );
        for (final m in nouvelles) {
          Notifications.ajouter(
            'Nouvelle mission : ${m.reference} · ${m.clientNom ?? ''}',
          );
        }
      }
    }
    _idsConnus = liste.map((m) => m.id).toSet();
    _premierChargement = false;
  }

  List<Mission> get missionsFiltrees {
    List<Mission> liste = missions;
    if (filtreActif == 'En cours') {
      liste = liste
          .where((m) => m.statut != 'LIVRE' && m.statut != 'ECHEC')
          .toList();
    } else if (filtreActif == 'Livrés') {
      liste = liste.where((m) => m.statut == 'LIVRE').toList();
    } else if (filtreActif == 'Échecs') {
      liste = liste.where((m) => m.statut == 'ECHEC').toList();
    }
    if (recherche.isNotEmpty) {
      liste = liste
          .where(
            (m) =>
                m.reference.toLowerCase().contains(recherche) ||
                (m.clientNom ?? '').toLowerCase().contains(recherche),
          )
          .toList();
    }
    return liste;
  }

  @override
  void initState() {
    super.initState();
    Notifications.charger().then((_) => charger());
    // Rafraîchissement automatique : rend la synchro visible
    timer = Timer.periodic(const Duration(seconds: 5), (_) => charger());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> charger() async {
    try {
      final data = await Api.missions();

      if (!mounted) return;

      _detecterNouvelles(data);
      _verifierMessages();
      setState(() {
        missions = data;
        erreur = null;
        chargement = false;
      });
    } on NonAuthentifie {
      if (!mounted) return;
      await Session.deconnecter(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        erreur = 'API injoignable ($baseUrl)';
        chargement = false;
      });
    }
  }

  Future<void> ajouter() async {
    final ref = TextEditingController();
    final nom = TextEditingController();
    final tel = TextEditingController();
    final adr = TextEditingController();
    String? errRef, errNom, errTel, errAdr;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) {
          bool valider() {
            final r = ref.text.trim().toUpperCase();
            final n = nom.text.trim();
            final t = tel.text.trim().replaceAll(' ', '');
            final a = adr.text.trim();
            errRef = RegExp(r'^COL-\d{4}-\d{4}$').hasMatch(r)
                ? null
                : 'Référence : format COL-2026-0001';
            errNom =
                RegExp(r"^\p{L}[\p{L} '-]{1,99}$", unicode: true).hasMatch(n)
                ? null
                : 'Client : au moins 2 lettres, sans chiffres';
            errTel = (t.isNotEmpty && !RegExp(r'^(\+216)?\d{8}$').hasMatch(t))
                ? 'Téléphone : 8 chiffres, avec ou sans +216'
                : null;
            errAdr = a.length < 3 ? 'Adresse obligatoire' : null;
            setD(() {});
            return errRef == null &&
                errNom == null &&
                errTel == null &&
                errAdr == null;
          }

          return AlertDialog(
            title: const Text('Nouveau colis trouvé'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: ref,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Référence *',
                      hintText: 'COL-2026-0001',
                      errorText: errRef,
                    ),
                  ),
                  TextField(
                    controller: nom,
                    decoration: InputDecoration(
                      labelText: 'Client *',
                      errorText: errNom,
                    ),
                  ),
                  TextField(
                    controller: tel,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Téléphone du client',
                      errorText: errTel,
                    ),
                  ),
                  TextField(
                    controller: adr,
                    decoration: InputDecoration(
                      labelText: 'Adresse *',
                      errorText: errAdr,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () {
                  if (valider()) Navigator.pop(c, true);
                },
                child: const Text('Ajouter'),
              ),
            ],
          );
        },
      ),
    );

    if (ok == true) {
      try {
        await Api.creer({
          'reference': ref.text.trim().toUpperCase(),
          'client_nom': nom.text.trim(),
          'client_tel': tel.text.trim(),
          'adresse': adr.text.trim(),
          'date_mission': DateTime.now().toIso8601String().substring(0, 10),
        });
        await charger();
      } on NonAuthentifie {
        if (!mounted) return;
        await Session.deconnecter(context);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final livrees = missions.where((m) => m.statut == 'LIVRE').length;
    final echecs = missions.where((m) => m.statut == 'ECHEC').length;
    final enCours = missions.length - livrees - echecs;
    final listeAffichee = missionsFiltrees;

    return Scaffold(
      appBar: AppBar(
        title: Text('Bonjour, ${Session.livreur?.nom ?? ''}'),
        actions: [
          IconButton(
            tooltip: 'Messages',
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChatScreen()),
            ),
          ),

          ValueListenableBuilder<List<Notif>>(
            valueListenable: Notifications.liste,
            builder: (_, liste, __) {
              final nb = liste.where((n) => !n.lue).length;
              return IconButton(
                tooltip: 'Notifications',
                icon: Badge(
                  isLabelVisible: nb > 0,
                  label: Text('$nb'),
                  child: const Icon(Icons.notifications),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                ),
              );
            },
          ),

          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => Session.deconnecter(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: ajouter,
        icon: const Icon(Icons.add),
        label: const Text('Colis'),
      ),
      body: RefreshIndicator(
        onRefresh: charger,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (erreur != null)
              Card(
                color: Colors.red.shade50,
                child: ListTile(
                  leading: const Icon(Icons.wifi_off, color: Colors.red),
                  title: Text(erreur!),
                ),
              ),
            Row(
              children: [
                CompteurCard(
                  titre: 'En cours',
                  valeur: enCours,
                  couleur: Colors.orange,
                  actif: filtreActif == 'En cours',
                  onTap: () => setState(() {
                    filtreActif = filtreActif == 'En cours' ? null : 'En cours';
                  }),
                ),
                CompteurCard(
                  titre: 'Livrés',
                  valeur: livrees,
                  couleur: Colors.green,
                  actif: filtreActif == 'Livrés',
                  onTap: () => setState(() {
                    filtreActif = filtreActif == 'Livrés' ? null : 'Livrés';
                  }),
                ),
                CompteurCard(
                  titre: 'Échecs',
                  valeur: echecs,
                  couleur: Colors.red,
                  actif: filtreActif == 'Échecs',
                  onTap: () => setState(() {
                    filtreActif = filtreActif == 'Échecs' ? null : 'Échecs';
                  }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Référence ou nom du client',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) =>
                  setState(() => recherche = v.trim().toLowerCase()),
            ),
            if (filtreActif != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ' $filtreActif (${listeAffichee.length})',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => filtreActif = null),
                      icon: const Icon(Icons.clear_all, size: 18),
                      label: const Text('Afficher tout'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (chargement)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (!chargement && listeAffichee.isEmpty && erreur == null)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    missions.isEmpty
                        ? 'Aucune mission pour le moment'
                        : 'Aucune mission "${filtreActif!}"',
                  ),
                ),
              ),
            ...listeAffichee.map(
              (m) => Card(
                child: ListTile(
                  leading: Icon(
                    iconeStatut(m.statut),
                    color: couleurStatut(m.statut),
                    size: 32,
                  ),
                  title: Text('${m.reference} · ${m.clientNom ?? ''}'),
                  subtitle: Text(m.adresse ?? ''),
                  trailing: Chip(
                    label: Text(libelleStatut(m.statut)),
                    backgroundColor: couleurStatut(m.statut)
                        .withValues(alpha: 0.15),
                    side: BorderSide.none,
                  ),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MissionDetailScreen(mission: m),
                      ),
                    );
                    charger();
                  },
                ),
              ),
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
