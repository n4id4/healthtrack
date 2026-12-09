import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/journal_service.dart';

class RecordingJournalService extends JournalService {
  String? endpoint;
  Map<String, String>? queryParameters;
  Map<String, dynamic>? body;
  bool? requiresAuth;

  @override
  Future<List<T>> getAllPages<T>(
    String endpoint, {
    Map<String, String> queryParameters = const {},
    int pageSize = 100,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return [
      fromJson({
        'id': 42,
        'category': 'Nutrition',
        'content': '2l vode',
        'entryDate': '2026-12-07T10:00:00Z',
      }),
    ];
  }

  @override
  Future<void> postVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
    bool allowUnauthorized = false,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
  }

  @override
  Future<void> delete(String endpoint) async {
    this.endpoint = endpoint;
  }
}

void main() {
  test(
    'loads and maps journal entries for the selected calendar day',
    () async {
      final service = RecordingJournalService();
      final entries = await service.getMyJournal(DateTime(2026, 12, 7, 18, 30));

      expect(service.endpoint, '/Journal/me');
      expect(service.queryParameters, {'date': '2026-12-07T00:00:00.000'});
      expect(entries.single.id, 42);
      expect(entries.single.category, 'Nutrition');
      expect(entries.single.content, '2l vode');
      expect(entries.single.entryDate.toUtc(), DateTime.utc(2026, 12, 7, 10));
    },
  );

  test('adds a journal entry with category and content', () async {
    final service = RecordingJournalService();
    await service.addMyJournalEntry('Nutrition', '2l vode');

    expect(service.endpoint, '/Journal/me');
    expect(service.body, {'category': 'Nutrition', 'content': '2l vode'});
    expect(service.requiresAuth, isTrue);
  });

  test('deletes the selected journal entry', () async {
    final service = RecordingJournalService();
    await service.deleteMyJournalEntry(42);

    expect(service.endpoint, '/Journal/me/42');
  });
}
