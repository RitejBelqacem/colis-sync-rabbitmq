import 'package:flutter/foundation.dart';

// Adresse de l'API : change selon l'appareil
String get baseUrl {
  const custom = String.fromEnvironment('API_URL');
  if (custom.isNotEmpty) return custom;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://192.168.1.5:3001'; 
  }
  return 'http://localhost:3001';
}
