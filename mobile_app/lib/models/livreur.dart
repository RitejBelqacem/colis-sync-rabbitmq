class Livreur {
  final int id;
  final String nom;

  const Livreur({required this.id, required this.nom});

  factory Livreur.fromJson(Map<String, dynamic> j) =>
      Livreur(id: j['id'], nom: j['nom']);

  Map<String, dynamic> toJson() => {'id': id, 'nom': nom};
}
