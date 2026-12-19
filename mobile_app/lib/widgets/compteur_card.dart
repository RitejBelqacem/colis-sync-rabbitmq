import 'package:flutter/material.dart';

class CompteurCard extends StatelessWidget {
  final String titre;
  final int valeur;
  final Color couleur;
  final VoidCallback? onTap;
  final bool actif;

  const CompteurCard({
    super.key,
    required this.titre,
    required this.valeur,
    required this.couleur,
    this.onTap,
    this.actif = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: couleur.withValues(alpha: actif ? 0.22 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: actif ? BorderSide(color: couleur, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Text(
                  '$valeur',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: couleur,
                  ),
                ),
                Text(titre),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
