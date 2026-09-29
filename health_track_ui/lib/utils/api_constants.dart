import 'package:flutter/foundation.dart';

class ApiConstants {
  // Promijenite ovu URL adresu u zavisnosti od toga gdje vam radi backend
  // Za lokalno testiranje na mobilnom emulatoru: 10.0.2.2
  // Za lokalno testiranje na desktop-u: localhost
  // Za stvarni uređaj: IP adresa vašeg računara
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:5183';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5183';
    }

    return 'http://localhost:5183';
  }

  static String get apiUrl => '$baseUrl/api';
  
  // Auth endpoints
  static String get loginEndpoint => '$apiUrl/Auth/login';
  static String get registerEndpoint => '$apiUrl/Auth/register';
  
  // Headers
  static Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };
  
  static Map<String, String> headersWithToken(String token) => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };
}
