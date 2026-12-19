class Mission {
  final int id;
  final String colisUuid;
  final String reference;
  final String? clientNom;
  final String? clientTel;
  final String? adresse;
  final String dateMission;
  final String statut;
  final String? motifEchec;
  final String? remarqueClient;
  final String? lastSource;

  Mission.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      colisUuid = j['colis_uuid'],
      reference = j['reference'],
      clientNom = j['client_nom'],
      clientTel = j['client_tel'],
      adresse = j['adresse'],
      dateMission = j['date_mission'] ?? '',
      statut = j['statut'] ?? 'EN_COURS',
      motifEchec = j['motif_echec'],
      remarqueClient = j['remarque_client'],
      lastSource = j['last_source'];
}
