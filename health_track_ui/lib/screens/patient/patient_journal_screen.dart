import 'package:flutter/material.dart';

import '../../models/journal_entry_model.dart';
import '../../services/journal_service.dart';
import '../../widgets/doctor_bottom_navbar.dart';

class _JournalCategory {
  final String key;
  final String title;
  final IconData icon;
  final Color iconColor;
  final String hint;

  const _JournalCategory({
    required this.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.hint,
  });
}

const _categories = <_JournalCategory>[
  _JournalCategory(
    key: 'Supplements',
    title: 'Suplementi',
    icon: Icons.medication,
    iconColor: Color(0xFF3B82F6),
    hint: 'Npr. Vitamin C',
  ),
  _JournalCategory(
    key: 'SelfImprovement',
    title: 'Samopoboljšanje',
    icon: Icons.flag,
    iconColor: Color(0xFFE53935),
    hint: 'Npr. Dobra produktivnost',
  ),
  _JournalCategory(
    key: 'Nutrition',
    title: 'Ishrana',
    icon: Icons.ramen_dining,
    iconColor: Color(0xFF43A047),
    hint: 'Npr. 2l vode',
  ),
  _JournalCategory(
    key: 'Gratitude',
    title: 'Zahvalnost',
    icon: Icons.self_improvement,
    iconColor: Color(0xFFF9A825),
    hint: 'Npr. Na porodici',
  ),
];

const _monthNames = [
  'Januar',
  'Februar',
  'Mart',
  'April',
  'Maj',
  'Juni',
  'Juli',
  'August',
  'Septembar',
  'Oktobar',
  'Novembar',
  'Decembar',
];

class HealthJournalScreen extends StatefulWidget {
  final bool isDoctor;

  const HealthJournalScreen({super.key, this.isDoctor = false});

  @override
  State<HealthJournalScreen> createState() => _HealthJournalScreenState();
}

class _HealthJournalScreenState extends State<HealthJournalScreen> {
  final JournalService _journalService = JournalService();

  bool _isLoading = true;
  String? _errorMessage;
  List<JournalEntryModel> _entries = const [];
  final Set<String> _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final entries = await _journalService.getMyJournal(DateTime.now());
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  List<JournalEntryModel> _entriesFor(String key) =>
      _entries.where((e) => e.category == key).toList();

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
    );
  }

  Future<void> _addEntry(_JournalCategory category) async {
    final controller = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(category.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: category.hint),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Otkaži'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Dodaj'),
          ),
        ],
      ),
    );

    final trimmed = content?.trim() ?? '';
    if (trimmed.isEmpty) return;

    try {
      await _journalService.addMyJournalEntry(category.key, trimmed);
      await _loadEntries();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteEntry(JournalEntryModel entry) async {
    try {
      await _journalService.deleteMyJournalEntry(entry.id);
      if (!mounted) return;
      setState(
        () => _entries = _entries.where((e) => e.id != entry.id).toList(),
      );
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final content = RefreshIndicator(
      onRefresh: _loadEntries,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        children: [
          const Text(
            'Dnevnik',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Danas, ${now.day} ${_monthNames[now.month - 1]}',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2A2F35),
            ),
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 50),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
              ),
            )
          else if (_errorMessage != null)
            Column(
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: _loadEntries,
                  child: const Text('Pokušaj ponovo'),
                ),
              ],
            )
          else
            ..._categories.map(_buildCategoryCard),
        ],
      ),
    );

    if (!widget.isDoctor) return content;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FC),
      body: SafeArea(child: content),
      bottomNavigationBar: const DoctorBottomNavBar(currentPage: 'reports'),
    );
  }

  Widget _buildCategoryCard(_JournalCategory category) {
    final items = _entriesFor(category.key);
    final isExpanded = _expanded.contains(category.key);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x150D2136),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() {
              if (isExpanded) {
                _expanded.remove(category.key);
              } else {
                _expanded.add(category.key);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(category.icon, color: category.iconColor, size: 24),
                      const SizedBox(width: 10),
                      Text(
                        category.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${items.length}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2F9CFF),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: const Color(0xFF798491),
                      ),
                    ],
                  ),
                  if (!isExpanded && items.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      items.map((e) => e.content).join(', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: Color(0xFF9AA3AF),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                children: [
                  ...items.map(
                    (entry) => _EntryPill(
                      text: entry.content,
                      onDelete: () => _deleteEntry(entry),
                    ),
                  ),
                  _AddPill(onTap: () => _addEntry(category)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryPill extends StatelessWidget {
  final String text;
  final VoidCallback onDelete;

  const _EntryPill({required this.text, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: onDelete,
            child: const Icon(Icons.close, size: 18, color: Color(0xFF9AA3AF)),
          ),
        ],
      ),
    );
  }
}

class _AddPill extends StatelessWidget {
  final VoidCallback onTap;

  const _AddPill({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.add, color: Color(0xFF6B7280)),
      ),
    );
  }
}
