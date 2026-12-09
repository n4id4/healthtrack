import '../models/journal_entry_model.dart';
import 'base_api_service.dart';

class JournalService extends BaseApiService {
  Future<List<JournalEntryModel>> getMyJournal(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    return getAllPages<JournalEntryModel>(
      '/Journal/me',
      queryParameters: {'date': day.toIso8601String()},
      fromJson: (json) => JournalEntryModel.fromJson(json),
    );
  }

  Future<void> addMyJournalEntry(String category, String content) async {
    await postVoid(
      '/Journal/me',
      body: {'category': category, 'content': content},
    );
  }

  Future<void> deleteMyJournalEntry(int entryId) async {
    await delete('/Journal/me/$entryId');
  }
}
