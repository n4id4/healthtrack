import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/utils/api_constants.dart';

void main() {
  test('validates and normalizes HTTP and HTTPS API origins', () {
    expect(
      ApiConstants.validateBaseUrl('http://10.0.2.2:5183/'),
      'http://10.0.2.2:5183',
    );
    expect(
      ApiConstants.validateBaseUrl('https://example.com'),
      'https://example.com',
    );
  });

  test('rejects missing and malformed API origins', () {
    for (final value in [
      '',
      'localhost:5183',
      'ftp://example.com',
      'http://example.com/api',
      'http://user:pass@example.com',
      'http://example.com?x=1',
      'http://example.com#fragment',
    ]) {
      expect(() => ApiConstants.validateBaseUrl(value), throwsStateError);
    }
  });

  test('reads the compile-time API_BASE_URL', () {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isEmpty) {
      expect(() => ApiConstants.baseUrl, throwsStateError);
    } else {
      expect(ApiConstants.baseUrl, ApiConstants.validateBaseUrl(configured));
      expect(ApiConstants.apiUrl, '${ApiConstants.baseUrl}/api');
    }
  });
}
