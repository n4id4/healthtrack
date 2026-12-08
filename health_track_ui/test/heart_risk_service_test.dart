import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/heart_risk_service.dart';

class RecordingHeartRiskService extends HeartRiskService {
  String? endpoint;
  Map<String, dynamic>? body;
  Map<String, String>? queryParameters;
  bool? requiresAuth;
  bool emailEnabled = true;

  @override
  Future<T> post<T>(
    String endpoint, {
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic>) fromJson,
    bool requiresAuth = true,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
    return fromJson({
      'probability': 0.25,
      'bloodPressureRecordedAt': '2026-12-07T10:00:00Z',
      'weightRecordedAt': '2026-12-06T09:00:00Z',
      'heightRecordedAt': null,
      'notice': 'Notice',
      'band': 'Moderate',
      'recommendationCreated': true,
    });
  }

  @override
  Future<T> get<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return fromJson({'enabled': emailEnabled});
  }

  @override
  Future<void> putVoid(
    String endpoint, {
    required Map<String, dynamic> body,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
  }
}

void main() {
  test('submits risk assessment and maps the response', () async {
    final service = RecordingHeartRiskService();
    final result = await service.assessHeartRisk(
      hasKnownCoronaryDisease: false,
    );

    expect(service.endpoint, '/heart-risk/assessment');
    expect(service.body, {'hasKnownCoronaryDisease': false});
    expect(service.requiresAuth, isTrue);
    expect(result.probability, 0.25);
    expect(
      result.bloodPressureRecordedAt!.toUtc(),
      DateTime.utc(2026, 12, 7, 10),
    );
    expect(result.weightRecordedAt!.toUtc(), DateTime.utc(2026, 12, 6, 9));
    expect(result.heightRecordedAt, isNull);
    expect(result.notice, 'Notice');
    expect(result.band, 'Moderate');
    expect(result.recommendationCreated, isTrue);

    await service.assessHeartRisk(hasKnownCoronaryDisease: true);
    expect(service.body, {'hasKnownCoronaryDisease': true});
  });

  test('loads the email preference', () async {
    final service = RecordingHeartRiskService();
    expect(await service.getHeartRiskEmailEnabled(), isTrue);
    expect(service.endpoint, '/heart-risk/email-preference');
    expect(service.queryParameters, isNull);
    service.emailEnabled = false;
    expect(await service.getHeartRiskEmailEnabled(), isFalse);
  });

  test('updates the email preference', () async {
    final service = RecordingHeartRiskService();
    await service.setHeartRiskEmailEnabled(true);
    expect(service.endpoint, '/heart-risk/email-preference');
    expect(service.body, {'enabled': true});
    await service.setHeartRiskEmailEnabled(false);
    expect(service.body, {'enabled': false});
  });
}
