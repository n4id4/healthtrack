import 'package:flutter/material.dart';

import '../../enums/disease_type.dart';
import '../../l10n/app_localizations.dart';
import '../../models/therapy_model.dart';
import '../../services/patient_service.dart';

class PatientTherapiesScreen extends StatefulWidget {
  const PatientTherapiesScreen({super.key});

  @override
  State<PatientTherapiesScreen> createState() => _PatientTherapiesScreenState();
}

class _PatientTherapiesScreenState extends State<PatientTherapiesScreen> {
  final PatientService _patientService = PatientService();

  bool _isLoading = true;
  String? _errorMessage;
  List<TherapyModel> _therapies = const [];
  final Set<int> _expandedIds = <int>{};

  @override
  void initState() {
    super.initState();
    _loadTherapies();
  }

  Future<void> _loadTherapies() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final therapies = await _patientService.getMyTherapies();
      if (!mounted) {
        return;
      }

      setState(() {
        _therapies = therapies;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleTaken(TherapyModel therapy) async {
    final updatedValue = !therapy.takenToday;

    setState(() {
      _therapies = _therapies
          .map(
            (t) =>
                t.id == therapy.id ? t.copyWith(takenToday: updatedValue) : t,
          )
          .toList();
    });

    try {
      await _patientService.markMyTherapyTaken(therapy.id, updatedValue);
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _therapies = _therapies
            .map(
              (t) => t.id == therapy.id
                  ? t.copyWith(takenToday: !updatedValue)
                  : t,
            )
            .toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<void> _saveReminder(TherapyModel therapy, _ReminderData r) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _patientService.updateMyTherapyReminder(
        therapy.id,
        enabled: r.enabled,
        title: r.title,
        message: r.message,
        time: r.time,
        emailEnabled: r.emailEnabled,
      );
      if (!mounted) return;
      setState(() {
        _therapies = _therapies
            .map(
              (t) => t.id == therapy.id
                  ? t.copyWith(
                      reminderEnabled: r.enabled,
                      reminderTitle: r.title,
                      reminderMessage: r.message,
                      reminderTime: r.time ?? '08:00',
                      reminderEmailEnabled: r.emailEnabled,
                    )
                  : t,
            )
            .toList();
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Podsjetnik je spremljen')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadTherapies,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        children: [
          Text(
            AppLocalizations.of(context).therapies,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 10),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 50),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
              ),
            )
          else if (_errorMessage != null)
            _ErrorCard(errorMessage: _errorMessage!, onRetry: _loadTherapies)
          else if (_therapies.isEmpty)
            const _EmptyCard()
          else
            ..._therapies.map((therapy) {
              final isExpanded = _expandedIds.contains(therapy.id);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            therapy.displayName,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => _toggleTaken(therapy),
                          borderRadius: BorderRadius.circular(14),
                          child: Icon(
                            therapy.takenToday
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 26,
                            color: therapy.takenToday
                                ? const Color(0xFF2F9CFF)
                                : const Color(0xFF2A2F35),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          _iconForDiseaseType(therapy.diseaseType),
                          size: 15,
                          color: const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          diseaseTypeLabel(therapy.diseaseType),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      therapy.instructions?.trim().isNotEmpty == true
                          ? therapy.instructions!
                          : 'Po instrukcijama doktora pacijent uzima terapiju.',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        color: Color(0xFF454D57),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 180),
                      crossFadeState: isExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox(height: 0),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(height: 1, color: Color(0xFFE8EEF5)),
                            const SizedBox(height: 8),
                            if (therapy.medicationInfo?.trim().isNotEmpty ==
                                true) ...[
                              const Text(
                                'Informacije o lijeku',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF111827),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                therapy.medicationInfo!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.3,
                                  color: Color(0xFF454D57),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            _TherapyReminderEditor(
                              key: ValueKey('reminder-${therapy.id}'),
                              therapy: therapy,
                              onSave: (r) => _saveReminder(therapy, r),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Početak terapije: ${_formatDate(therapy.startDate)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF677381),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (therapy.endDate != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Kraj terapije: ${_formatDate(therapy.endDate!)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF677381),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (therapy.frequency?.trim().isNotEmpty ==
                                true) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Učestalost: ${therapy.frequency}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF677381),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              therapy.isActive
                                  ? 'Status: Aktivna'
                                  : 'Status: Neaktivna',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF677381),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            if (isExpanded) {
                              _expandedIds.remove(therapy.id);
                            } else {
                              _expandedIds.add(therapy.id);
                            }
                          });
                        },
                        child: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 24,
                          color: const Color(0xFF798491),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  IconData _iconForDiseaseType(DiseaseType type) {
    switch (type) {
      case DiseaseType.cardiovascular:
        return Icons.favorite;
      case DiseaseType.respiratory:
        return Icons.air;
      case DiseaseType.neurological:
        return Icons.psychology;
      case DiseaseType.endocrine:
        return Icons.bloodtype;
      case DiseaseType.gastrointestinal:
        return Icons.local_hospital;
      case DiseaseType.musculoskeletal:
        return Icons.accessibility_new;
      case DiseaseType.other:
        return Icons.medical_services_outlined;
    }
  }

  String _formatDate(DateTime value) {
    final d = value.toLocal();
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }
}

class _ErrorCard extends StatelessWidget {
  final String errorMessage;
  final VoidCallback onRetry;

  const _ErrorCard({required this.errorMessage, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E8EF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Greška pri učitavanju terapija',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(errorMessage),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            child: Text(AppLocalizations.of(context).retry),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E8EF)),
      ),
      child: const Text(
        'Nema aktivnih terapija.',
        style: TextStyle(color: Color(0xFF657385), fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ReminderData {
  const _ReminderData({
    required this.enabled,
    required this.title,
    required this.message,
    required this.time,
    required this.emailEnabled,
  });

  final bool enabled;
  final String? title;
  final String? message;
  final String? time;
  final bool emailEnabled;
}

class _TherapyReminderEditor extends StatefulWidget {
  const _TherapyReminderEditor({
    super.key,
    required this.therapy,
    required this.onSave,
  });

  final TherapyModel therapy;
  final Future<void> Function(_ReminderData) onSave;

  @override
  State<_TherapyReminderEditor> createState() => _TherapyReminderEditorState();
}

class _TherapyReminderEditorState extends State<_TherapyReminderEditor> {
  late bool _enabled;
  late bool _emailEnabled;
  late final TextEditingController _title;
  late final TextEditingController _message;
  late final TextEditingController _time;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.therapy;
    _enabled = t.reminderEnabled || t.hasReminder;
    _emailEnabled = t.reminderEmailEnabled;
    _title = TextEditingController(text: t.reminderTitle ?? '');
    _message = TextEditingController(text: t.reminderMessage ?? '');
    _time = TextEditingController(text: t.reminderTime ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    _time.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = _time.text.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 8,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    _time.text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    String? clean(String v) => v.trim().isEmpty ? null : v.trim();
    setState(() => _saving = true);
    await widget.onSave(
      _ReminderData(
        enabled: _enabled,
        title: clean(_title.text),
        message: clean(_message.text),
        time: clean(_time.text),
        emailEnabled: _emailEnabled,
      ),
    );
    if (mounted) setState(() => _saving = false);
  }

  InputDecoration _dec(String label, {String? hint, Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE6F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Podsjetnik',
                  style: TextStyle(
                    fontSize: 15,
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Checkbox(
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v ?? false),
              ),
            ],
          ),
          if (_enabled) ...[
            TextField(controller: _title, decoration: _dec('Naslov')),
            const SizedBox(height: 8),
            TextField(
              controller: _message,
              maxLines: 2,
              decoration: _dec('Poruka'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _time,
              readOnly: true,
              onTap: _pickTime,
              decoration: _dec(
                'Vrijeme (HH:MM)',
                hint: 'Zadano 08:00',
                suffix: const Icon(Icons.access_time),
              ),
            ),
            Row(
              children: [
                Checkbox(
                  value: _emailEnabled,
                  onChanged: (v) => setState(() => _emailEnabled = v ?? false),
                ),
                const Text('Email'),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '...' : 'SPREMI'),
            ),
          ),
        ],
      ),
    );
  }
}
