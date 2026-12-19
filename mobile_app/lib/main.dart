import 'package:flutter/material.dart';

import 'screens/login_screen.dart';
import 'screens/missions_screen.dart';
import 'services/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Session.charger(); // relit le jeton enregistré
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Livreur',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0),
        useMaterial3: true,
      ),
      initialRoute: Session.connecte ? '/missions' : '/login',
      routes: {
        '/login': (_) => const LoginScreen(),
        '/missions': (_) => const MissionsScreen(),
      },
    );
  }
}
