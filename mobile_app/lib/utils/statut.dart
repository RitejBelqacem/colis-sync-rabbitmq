import 'package:flutter/material.dart';

Color couleurStatut(String s) {
  switch (s) {
    case 'LIVRE':
      return Colors.green;
    case 'ECHEC':
      return Colors.red;
    default:
      return Colors.orange;
  }
}

String libelleStatut(String s) {
  switch (s) {
    case 'LIVRE':
      return 'Livré';
    case 'ECHEC':
      return 'Échec';
    default:
      return 'En cours';
  }
}

IconData iconeStatut(String s) {
  switch (s) {
    case 'LIVRE':
      return Icons.check_circle;
    case 'ECHEC':
      return Icons.cancel;
    default:
      return Icons.local_shipping;
  }
}
