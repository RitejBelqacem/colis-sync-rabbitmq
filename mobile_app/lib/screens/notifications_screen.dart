import 'package:flutter/material.dart';

import '../services/notifications.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  String _date(DateTime d) {
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)} ${z(d.hour)}:${z(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Tout marquer comme lu',
            icon: const Icon(Icons.done_all),
            onPressed: Notifications.toutLire,
          ),
          IconButton(
            tooltip: 'Vider la liste',
            icon: const Icon(Icons.delete_outline),
            onPressed: Notifications.vider,
          ),
        ],
      ),
      body: ValueListenableBuilder<List<Notif>>(
        valueListenable: Notifications.liste,
        builder: (_, liste, __) {
          if (liste.isEmpty) {
            return const Center(child: Text('Aucune notification'));
          }
          return ListView.separated(
            itemCount: liste.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final n = liste[i];
              return ListTile(
                leading: Icon(
                  n.lue ? Icons.notifications_none : Icons.notifications_active,
                  color: n.lue ? Colors.grey : Colors.teal,
                ),
                title: Text(
                  n.texte,
                  style: TextStyle(
                    fontWeight: n.lue ? FontWeight.normal : FontWeight.w600,
                  ),
                ),
                subtitle: Text(_date(n.date)),
              );
            },
          );
        },
      ),
    );
  }
}
