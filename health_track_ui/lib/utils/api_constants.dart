class ApiConstants {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String validateBaseUrl(String value) {
    final trimmed = value.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw StateError(
        'API_BASE_URL mora biti apsolutna HTTP(S) adresa bez putanje, '
        'npr. --dart-define=API_BASE_URL=http://localhost:5183',
      );
    }
    return uri.toString().replaceFirst(RegExp(r'/$'), '');
  }

  static String get baseUrl => validateBaseUrl(_configuredBaseUrl);
  static String get apiUrl => '$baseUrl/api';
  static String get loginEndpoint => '$apiUrl/Auth/login';
  static String get registerEndpoint => '$apiUrl/Auth/register';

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
