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
            (t) => t.id == therapy.id
                ? t.copyWith(takenToday: updatedValue)
                : t,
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
                            if (therapy.hasReminder) ...[
                              const Text(
                                'Podsjetnik',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF111827),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (therapy.reminderTitle?.trim().isNotEmpty ==
                                  true)
                                Text(
                                  therapy.reminderTitle!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF454D57),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              if (therapy.reminderMessage?.trim().isNotEmpty ==
                                  true)
                                Text(
                                  therapy.reminderMessage!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF454D57),
                                  ),
                                ),
                              if (therapy.reminderTime?.trim().isNotEmpty ==
                                  true)
                                Text(
                                  'Vrijeme: ${therapy.reminderTime}${therapy.reminderEmailEnabled ? ' (email)' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF677381),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              const SizedBox(height: 8),
                            ],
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
