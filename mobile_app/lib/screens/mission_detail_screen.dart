import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/mission.dart';
import '../services/api.dart';
import '../services/session.dart';
import '../utils/statut.dart';

class MissionDetailScreen extends StatefulWidget {
  final Mission mission;

  const MissionDetailScreen({super.key, required this.mission});

  @override
  State<MissionDetailScreen> createState() => _MissionDetailScreenState();
}

class _MissionDetailScreenState extends State<MissionDetailScreen> {
  bool occupe = false;

  Mission get m => widget.mission;

  void _message(String texte) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> appliquer(String statut, {String? motif}) async {
    setState(() => occupe = true);
    try {
      await Api.changerStatut(m.id, statut, motif: motif);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on NonAuthentifie {
      if (!mounted) return;
      await Session.deconnecter(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => occupe = false);
      _message('Erreur : $e');
    }
  }

  Future<void> _appeler(String tel) async {
    final uri = Uri(scheme: 'tel', path: tel.replaceAll(' ', ''));

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Impossible d\'appeler $tel')));
    }
  }

  Future<void> echec() async {
    final motif = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("Motif de l'échec"),
        content: TextField(
          controller: motif,
          decoration: const InputDecoration(hintText: 'Ex. client absent'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (ok == true && motif.text.trim().isNotEmpty) {
      await appliquer('ECHEC', motif: motif.text.trim());
    }
  }

  Future<void> supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Retirer cette mission ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Non'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Oui'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await Api.supprimer(m.id);
        if (!mounted) return;
        Navigator.pop(context, true);
      } on NonAuthentifie {
        if (!mounted) return;
        await Session.deconnecter(context);
      } catch (e) {
        if (!mounted) return;
        _message('Erreur : $e');
      }
    }
  }

  Widget _ligne(IconData icone, String titre, String? valeur) {
    return ListTile(
      leading: Icon(icone),
      title: Text(titre, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        (valeur == null || valeur.isEmpty) ? '—' : valeur,
        style: const TextStyle(fontSize: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final couleur = couleurStatut(m.statut);
    return Scaffold(
      appBar: AppBar(
        title: Text(m.reference),
        actions: [
          IconButton(
            tooltip: 'Retirer la mission',
            onPressed: occupe ? null : supprimer,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: ListView(
        children: [
          Container(
            color: couleur.withValues(alpha: 0.12),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(iconeStatut(m.statut), color: couleur, size: 36),
                const SizedBox(width: 12),
                Text(
                  libelleStatut(m.statut),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: couleur,
                  ),
                ),
              ],
            ),
          ),
          _ligne(Icons.person, 'Client', m.clientNom),
          ListTile(
            leading: const Icon(Icons.phone),
            title: const Text('Téléphone', style: TextStyle(fontSize: 12)),
            subtitle: Text(
              (m.clientTel == null || m.clientTel!.isEmpty)
                  ? '—'
                  : m.clientTel!,
              style: const TextStyle(fontSize: 16),
            ),
            trailing: (m.clientTel != null && m.clientTel!.isNotEmpty)
                ? IconButton(
                    tooltip: 'Appeler',
                    icon: const Icon(Icons.call, color: Colors.green),
                    onPressed: () => _appeler(m.clientTel!),
                  )
                : null,
          ),
          _ligne(Icons.place, 'Adresse', m.adresse),
          _ligne(Icons.event, 'Date de la mission', m.dateMission),
          if (m.statut == 'ECHEC')
            _ligne(Icons.report_problem, "Motif de l'échec", m.motifEchec),
          _ligne(Icons.sync, 'Dernière modification par', m.lastSource),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                    onPressed: occupe ? null : () => appliquer('LIVRE'),
                    icon: const Icon(Icons.check),
                    label: const Text('Livré'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: occupe ? null : echec,
                    icon: const Icon(Icons.close),
                    label: const Text('Échec'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
