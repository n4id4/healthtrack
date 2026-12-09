import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/base_api_service.dart';

class FakePagedService extends BaseApiService {
  final requests = <Map<String, String>>[];
  bool incomplete = false;

  @override
  Future<T> get<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    requests.add(queryParameters!);
    final page = int.parse(queryParameters['page']!);
    final count = page == 0 ? 100 : (incomplete ? 0 : 5);
    return fromJson({
      'totalCount': 105,
      'resultList': List.generate(count, (i) => {'id': page * 100 + i}),
    });
  }
}

void main() {
  test('loads all pages and preserves filters', () async {
    final service = FakePagedService();
    final ids = await service.getAllPages<int>(
      '/items',
      queryParameters: {'search': 'example'},
      fromJson: (json) => json['id'] as int,
    );
    expect(ids.length, 105);
    expect(ids.last, 104);
    expect(service.requests.map((request) => request['page']), ['0', '1']);
    expect(
      service.requests.every((request) => request['search'] == 'example'),
      isTrue,
    );
  });

  test('does not silently return incomplete results', () async {
    final service = FakePagedService()..incomplete = true;
    expect(
      service.getAllPages<int>('/items', fromJson: (json) => json['id'] as int),
      throwsStateError,
    );
  });
}
