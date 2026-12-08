import 'package:flutter/material.dart';

import '../../enums/disease_type.dart';
import '../../l10n/app_localizations.dart';
import '../../models/therapy_model.dart';
import '../../services/therapy_service.dart';
import '../../widgets/doctor_bottom_navbar.dart';

class DoctorPatientTherapiesScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const DoctorPatientTherapiesScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<DoctorPatientTherapiesScreen> createState() =>
      _DoctorPatientTherapiesScreenState();
}

class _DoctorPatientTherapiesScreenState
    extends State<DoctorPatientTherapiesScreen> {
  final TherapyService _therapyService = TherapyService();

  bool _isLoading = true;
  String? _errorMessage;
  List<TherapyModel> _therapies = const [];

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
      final therapies = await _therapyService.getTherapies(widget.patientId);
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

  Future<void> _addTherapy() async {
    final result = await _openTherapyDialog();
    if (result != true) {
      return;
    }

    await _loadTherapies();
  }

  Future<void> _editTherapy(TherapyModel therapy) async {
    final result = await _openTherapyDialog(existing: therapy);
    if (result != true) {
      return;
    }

    await _loadTherapies();
  }

  Future<void> _deleteTherapy(TherapyModel therapy) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Brisanje terapije'),
        content: Text(
          'Da li ste sigurni da želite obrisati terapiju "${therapy.therapyName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Obriši'),
          ),
        ],
      ),
    );

    if (confirm != true) {
      return;
    }

    try {
      await _therapyService.deleteTherapy(widget.patientId, therapy.id);
      await _loadTherapies();

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Terapija je obrisana.')));
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<bool?> _openTherapyDialog({TherapyModel? existing}) async {
    final nameController = TextEditingController(
      text: existing?.therapyName ?? '',
    );
    final dosageController = TextEditingController(
      text: existing?.dosage ?? '',
    );
    final frequencyController = TextEditingController(
      text: existing?.frequency ?? '',
    );
    final instructionsController = TextEditingController(
      text: existing?.instructions ?? '',
    );
    final medicationInfoController = TextEditingController(
      text: existing?.medicationInfo ?? '',
    );
    final sideEffectsController = TextEditingController(
      text: existing?.sideEffects ?? '',
    );
    final reminderTitleController = TextEditingController(
      text: existing?.reminderTitle ?? '',
    );
    final reminderMessageController = TextEditingController(
      text: existing?.reminderMessage ?? '',
    );
    String reminderTime = existing?.reminderTime ?? '';
    bool reminderEmailEnabled = existing?.reminderEmailEnabled ?? false;
    DiseaseType diseaseType = existing?.diseaseType ?? DiseaseType.other;
    final isMobileLayout = MediaQuery.of(context).size.width < 900;

    String? nullIfEmpty(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        bool isSaving = false;
        String? error;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Nova terapija' : 'Uredi terapiju',
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Naziv lijeka',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: dosageController,
                        decoration: const InputDecoration(
                          labelText: 'Doza (npr. 10mg)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: frequencyController,
                        decoration: const InputDecoration(
                          labelText: 'Učestalost (npr. 2 tablete dnevno)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: instructionsController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Instrukcije',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: medicationInfoController,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Informacije o lijeku',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: sideEffectsController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Nuspojave',
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (isMobileLayout) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<DiseaseType>(
                          initialValue: diseaseType,
                          decoration: const InputDecoration(
                            labelText: 'Vrsta bolesti',
                          ),
                          items: DiseaseType.values
                              .map(
                                (type) => DropdownMenuItem<DiseaseType>(
                                  value: type,
                                  child: Text(diseaseTypeLabel(type)),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              diseaseType = value;
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      const Text(
                        'Podsjetnik',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: reminderTitleController,
                        decoration: const InputDecoration(labelText: 'Naslov'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: reminderMessageController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Poruka'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final parts = reminderTime.split(':');
                                final initial = parts.length == 2
                                    ? TimeOfDay(
                                        hour: int.tryParse(parts[0]) ?? 8,
                                        minute: int.tryParse(parts[1]) ?? 0,
                                      )
                                    : const TimeOfDay(hour: 8, minute: 0);
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: initial,
                                );
                                if (picked != null) {
                                  setDialogState(() {
                                    reminderTime =
                                        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                  });
                                }
                              },
                              icon: const Icon(Icons.access_time, size: 18),
                              label: Text(
                                reminderTime.isEmpty
                                    ? 'Vrijeme (HH:MM)'
                                    : reminderTime,
                              ),
                            ),
                          ),
                          if (reminderTime.isNotEmpty)
                            IconButton(
                              tooltip: 'Ukloni vrijeme',
                              onPressed: () =>
                                  setDialogState(() => reminderTime = ''),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                        ],
                      ),
                      CheckboxListTile(
                        value: reminderEmailEnabled,
                        onChanged: (value) => setDialogState(
                          () => reminderEmailEnabled = value ?? false,
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text('Pošalji podsjetnik emailom'),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          error!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(AppLocalizations.of(context).cancel),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final trimmedName = nameController.text.trim();

                          if (trimmedName.isEmpty) {
                            setDialogState(() {
                              error = 'Naziv lijeka je obavezan.';
                            });
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            error = null;
                          });

                          final dosage = nullIfEmpty(dosageController.text);
                          final frequency = nullIfEmpty(
                            frequencyController.text,
                          );
                          final instructions = nullIfEmpty(
                            instructionsController.text,
                          );
                          final medicationInfo = nullIfEmpty(
                            medicationInfoController.text,
                          );
                          final title = nullIfEmpty(
                            reminderTitleController.text,
                          );
                          final message = nullIfEmpty(
                            reminderMessageController.text,
                          );
                          final time = nullIfEmpty(reminderTime);

                          try {
                            if (existing == null) {
                              await _therapyService.addTherapy(
                                widget.patientId,
                                trimmedName,
                                diseaseType: diseaseType,
                                dosage: dosage,
                                instructions: instructions,
                                medicationInfo: medicationInfo,
                                sideEffects: nullIfEmpty(
                                  sideEffectsController.text,
                                ),
                                frequency: frequency,
                                reminderTitle: title,
                                reminderMessage: message,
                                reminderTime: time,
                                reminderEmailEnabled: reminderEmailEnabled,
                              );
                            } else {
                              await _therapyService.updateTherapy(
                                widget.patientId,
                                existing.id,
                                therapyName: trimmedName,
                                diseaseType: diseaseType,
                                dosage: dosage,
                                instructions: instructions,
                                medicationInfo: medicationInfo,
                                sideEffects: sideEffectsController.text.trim(),
                                frequency: frequency,
                                startDate: existing.startDate,
                                endDate: existing.endDate,
                                isActive: existing.isActive,
                                reminderTitle: title,
                                reminderMessage: message,
                                reminderTime: time,
                                reminderEmailEnabled: reminderEmailEnabled,
                              );
                            }

                            if (!context.mounted) {
                              return;
                            }

                            Navigator.of(context).pop(true);
                          } catch (e) {
                            setDialogState(() {
                              isSaving = false;
                              error = e.toString().replaceAll(
                                'Exception: ',
                                '',
                              );
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(AppLocalizations.of(context).save),
                ),
              ],
            );
          },
        );
      },
    );

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isMobileLayout = MediaQuery.of(context).size.width < 900;
    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FC),
      bottomNavigationBar: isMobileLayout
          ? const DoctorBottomNavBar(currentPage: 'therapies')
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.chevron_left,
                      color: Color(0xFF2E7FEA),
                      size: 24,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Expanded(
                    child: Text(
                      'Terapije',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _addTherapy,
                    icon: const Icon(
                      Icons.add,
                      color: Color(0xFF2F9CFF),
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.patientName.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  widget.patientName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF5E6B78),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadTherapies,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  children: [
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF3B82F6),
                          ),
                        ),
                      )
                    else if (_errorMessage != null)
                      Container(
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
                            Text(_errorMessage!),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: _loadTherapies,
                              child: Text(AppLocalizations.of(context).retry),
                            ),
                          ],
                        ),
                      )
                    else if (_therapies.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE1E8EF)),
                        ),
                        child: const Text(
                          'Pacijent nema terapija.',
                          style: TextStyle(
                            color: Color(0xFF657385),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      ..._therapies.map(
                        (therapy) => Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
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
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      therapy.displayName,
                                      style: const TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF111827),
                                      ),
                                    ),
                                    if (isMobileLayout) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Icon(
                                            _iconForDiseaseType(
                                              therapy.diseaseType,
                                            ),
                                            size: 15,
                                            color: const Color(0xFF64748B),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            diseaseTypeLabel(
                                              therapy.diseaseType,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF6B7280),
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      therapy.instructions?.trim().isNotEmpty ==
                                              true
                                          ? therapy.instructions!
                                          : 'Po instrukcijama doktora pacijent uzima terapiju.',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.2,
                                        color: Color(0xFF454D57),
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
                                      const SizedBox(height: 2),
                                      Text(
                                        'Učestalost: ${therapy.frequency}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF677381),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () => _editTherapy(therapy),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.edit,
                                        color: Color(0xFF2F9CFF),
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _deleteTherapy(therapy),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.delete,
                                        color: Color(0xFFE53935),
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final d = value.toLocal();
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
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
}
