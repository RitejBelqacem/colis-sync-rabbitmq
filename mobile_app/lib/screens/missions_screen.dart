import 'dart:async';

import 'package:flutter/material.dart';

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

  List<Mission> get missionsFiltrees {
    if (filtreActif == 'En cours') {
      return missions
          .where((m) => m.statut != 'LIVRE' && m.statut != 'ECHEC')
          .toList();
    }
    if (filtreActif == 'Livrés') {
      return missions.where((m) => m.statut == 'LIVRE').toList();
    }
    if (filtreActif == 'Échecs') {
      return missions.where((m) => m.statut == 'ECHEC').toList();
    }
    return missions;
  }

  @override
  void initState() {
    super.initState();
    charger();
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
    final adr = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nouveau colis trouvé'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ref,
              decoration: const InputDecoration(labelText: 'Référence'),
            ),
            TextField(
              controller: nom,
              decoration: const InputDecoration(labelText: 'Client'),
            ),
            TextField(
              controller: adr,
              decoration: const InputDecoration(labelText: 'Adresse'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (ok == true && ref.text.trim().isNotEmpty) {
      try {
        await Api.creer({
          'reference': ref.text.trim(),
          'client_nom': nom.text.trim(),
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
