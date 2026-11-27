class JournalEntryModel {
  final int id;
  final String category;
  final String content;
  final DateTime entryDate;

  const JournalEntryModel({
    required this.id,
    required this.category,
    required this.content,
    required this.entryDate,
  });

  factory JournalEntryModel.fromJson(Map<String, dynamic> json) {
    return JournalEntryModel(
      id: json['id'] ?? 0,
      category: json['category'] ?? '',
      content: json['content'] ?? '',
      entryDate:
          DateTime.tryParse(json['entryDate']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
