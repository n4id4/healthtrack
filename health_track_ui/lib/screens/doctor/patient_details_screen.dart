import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../l10n/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../models/diagnosis_model.dart';
import '../../models/patient_model.dart';
import '../../models/patient_insert_request.dart';
import '../../models/therapy_model.dart';
import '../../enums/disease_type.dart';
import '../../services/appointment_service.dart';
import '../../services/diagnosis_service.dart';
import '../../services/patient_service.dart';
import '../../services/therapy_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/breadcrumb_helpers.dart';
import '../../widgets/breadcrumb.dart';
import '../../widgets/doctor_navbar.dart';
import '../../widgets/patient_basic_info_section.dart';
import '../../widgets/patient_contact_section.dart';
import '../../widgets/patient_medical_info_section.dart';
import '../../widgets/patient_physical_info_section.dart';

class PatientDetailsScreen extends StatefulWidget {
  final String patientId;

  const PatientDetailsScreen({super.key, required this.patientId});

  @override
  State<PatientDetailsScreen> createState() => _PatientDetailsScreenState();
}

class _PatientDetailsScreenState extends State<PatientDetailsScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _patientService = PatientService();
  final _appointmentService = AppointmentService();
  final _diagnosisService = DiagnosisService();
  final _therapyService = TherapyService();

  // Controllers
  final _firstNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _medicalHistoryController = TextEditingController();
  final _therapyController = TextEditingController();

  DateTime? _selectedDateOfBirth;
  DateTime? _selectedNextAppointment;
  String? _selectedBloodType;
  String? _selectedGender;
  bool _isActive = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  PatientModel? _patient;
  List<DiagnosisModel> _diagnoses = [];
  List<TherapyModel> _therapies = [];
  List<AppointmentModel> _appointments = [];

  late final TabController _tabController;

  String _normalizeGenderForApi(String? value) {
    final raw = value?.trim();
    if (raw == null || raw.isEmpty) {
      return 'O';
    }

    final upper = raw.toUpperCase();
    if (upper == 'M' || upper == 'MALE' || upper == 'MUSKI') {
      return 'M';
    }
    if (upper == 'F' ||
        upper == 'FEMALE' ||
        upper == 'WOMAN' ||
        upper == 'ZENSKI' ||
        upper == 'ŽENSKI') {
      return 'F';
    }
    if (upper == 'O' || upper == 'OTHER' || upper == 'OSTALO') {
      return 'O';
    }

    return 'O';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadPatientData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _firstNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _medicalHistoryController.dispose();
    _therapyController.dispose();
    super.dispose();
  }

  Future<void> _loadPatientData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _patientService.getPatientById(widget.patientId),
        _diagnosisService.getDiagnoses(widget.patientId),
        _therapyService.getTherapies(widget.patientId),
        _appointmentService.getAppointments(widget.patientId),
      ]);

      final patient = results[0] as PatientModel;
      _patient = patient;
      _diagnoses = results[1] as List<DiagnosisModel>;
      _therapies = results[2] as List<TherapyModel>;
      _appointments = results[3] as List<AppointmentModel>;

      final now = DateTime.now();
      final nextAppointment =
          _appointments.where((a) => a.appointmentDate.isAfter(now)).toList()
            ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));

      _selectedNextAppointment = nextAppointment.isNotEmpty
          ? nextAppointment.first.appointmentDate
          : null;

      // Popuni controllere sa podacima
      _firstNameController.text = '${patient.firstName} ${patient.lastName}';
      _phoneController.text = patient.phoneNumber ?? '';
      _emailController.text = patient.email;
      _addressController.text = patient.address ?? '';
      _selectedDateOfBirth = patient.dateOfBirth;
      _selectedBloodType = patient.bloodType;
      _selectedGender = _normalizeGenderForApi(patient.gender);
      _isActive = patient.isActive;

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _selectDate({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required Function(DateTime) onDateSelected,
  }) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: AppColors.textOnPrimary,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null) {
      setState(() {
        onDateSelected(picked);
      });
    }
  }

  Future<void> _savePatient() async {
    // Prvo provjerimo datum rođenja
    if (_selectedDateOfBirth == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).selectDateOfBirth),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // Zatim provjerimo ostala polja forme
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final selectedDateOfBirth = _selectedDateOfBirth;
      if (selectedDateOfBirth == null) {
        throw Exception('Datum rođenja je obavezan.');
      }

      // Parse name from the combined field
      final nameParts = _firstNameController.text.trim().split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts[0] : '';
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';

      // Generate username from email
      final userName = _emailController.text.split('@').first;

      final request = PatientInsertRequest(
        firstName: firstName,
        lastName: lastName,
        dateOfBirth: selectedDateOfBirth,
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        gender: _normalizeGenderForApi(_selectedGender),
        emergencyContact: _phoneController.text.trim(),
        bloodType: _selectedBloodType,
        email: _emailController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        userName: userName,
        isActive: _isActive,
      );

      await _patientService.updatePatient(widget.patientId, request);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pacijent uspješno ažuriran'),
          backgroundColor: AppColors.success,
        ),
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isSaving = false;
      });
    }
  }

  Future<void> _openAppointmentsModal() async {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    List<DateTime> availableSlots = [];
    DateTime? selectedSlot;
    final appointmentTypeController = TextEditingController(text: 'Kontrola');
    final locationController = TextEditingController();
    final notesController = TextEditingController();
    bool isSubmitting = false;
    bool isLoadingSlots = true;

    Future<void> loadSlots(StateSetter setDialogState) async {
      setDialogState(() {
        isLoadingSlots = true;
      });

      try {
        final slots = await _appointmentService.getAvailableAppointmentSlots(
          widget.patientId,
          selectedDate,
        );

        if (!mounted) return;

        setDialogState(() {
          availableSlots = slots;
          selectedSlot = slots.isNotEmpty ? slots.first : null;
          isLoadingSlots = false;
        });
      } catch (_) {
        if (!mounted) return;
        setDialogState(() {
          availableSlots = [];
          selectedSlot = null;
          isLoadingSlots = false;
        });
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (isLoadingSlots &&
                availableSlots.isEmpty &&
                selectedSlot == null) {
              loadSlots(setDialogState);
            }

            final sortedAppointments = [..._appointments]
              ..sort((a, b) => b.appointmentDate.compareTo(a.appointmentDate));

            return AlertDialog(
              title: const Text('Termini pacijenta'),
              content: SizedBox(
                width: 620,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Historija termina',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      if (sortedAppointments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Pacijent nema prethodno zakazane termine.',
                          ),
                        )
                      else
                        ...sortedAppointments.map(
                          (appointment) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.border),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat('dd/MM/yyyy HH:mm').format(
                                    appointment.appointmentDate.toLocal(),
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text('Tip: ${appointment.appointmentType}'),
                                Text('Status: ${appointment.status}'),
                                if ((appointment.doctorName ?? '').isNotEmpty)
                                  Text('Doktor: ${appointment.doctorName}'),
                                if ((appointment.location ?? '').isNotEmpty)
                                  Text('Lokacija: ${appointment.location}'),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text(
                        'Bukiraj novi termin',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      final picked = await showDatePicker(
                                        context: dialogContext,
                                        initialDate: selectedDate,
                                        firstDate: DateTime.now(),
                                        lastDate: DateTime(2100),
                                      );

                                      if (picked != null) {
                                        setDialogState(() {
                                          selectedDate = picked;
                                          availableSlots = [];
                                          selectedSlot = null;
                                        });

                                        await loadSlots(setDialogState);
                                      }
                                    },
                              icon: const Icon(Icons.calendar_today),
                              label: Text(
                                DateFormat('dd/MM/yyyy').format(selectedDate),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (isLoadingSlots)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(),
                        )
                      else if (availableSlots.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Nema slobodnih termina za odabrani datum.',
                          ),
                        )
                      else
                        DropdownButtonFormField<DateTime>(
                          initialValue: selectedSlot,
                          decoration: const InputDecoration(
                            labelText: 'Slobodni termini',
                            border: OutlineInputBorder(),
                          ),
                          items: availableSlots
                              .map(
                                (slot) => DropdownMenuItem<DateTime>(
                                  value: slot,
                                  child: Text(DateFormat('HH:mm').format(slot)),
                                ),
                              )
                              .toList(),
                          onChanged: isSubmitting
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    selectedSlot = value;
                                  });
                                },
                        ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: appointmentTypeController,
                        decoration: const InputDecoration(
                          labelText: 'Tip termina',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: locationController,
                        decoration: const InputDecoration(
                          labelText: 'Lokacija (opcionalno)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Napomena (opcionalno)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () {
                          Navigator.of(dialogContext).pop();
                        },
                  child: const Text('Zatvori'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final appointmentType = appointmentTypeController.text
                              .trim();
                          if (appointmentType.isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Unesi tip termina.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          final slot = selectedSlot;
                          if (slot == null) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Odaberi slobodan termin.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isSubmitting = true;
                          });

                          try {
                            await _appointmentService.addAppointment(
                              widget.patientId,
                              appointmentDate: slot,
                              appointmentType: appointmentType,
                              location: locationController.text.trim().isEmpty
                                  ? null
                                  : locationController.text.trim(),
                              notes: notesController.text.trim().isEmpty
                                  ? null
                                  : notesController.text.trim(),
                            );

                            final updatedAppointments = await _appointmentService
                                .getAppointments(widget.patientId);

                            if (!mounted) return;

                            setState(() {
                              _appointments = updatedAppointments;
                              _selectedNextAppointment = slot;
                            });

                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Termin je uspješno zakazan.'),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;
                            setDialogState(() {
                              isSubmitting = false;
                            });

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceAll('Exception: ', ''),
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Bukiraj termin'),
                ),
              ],
            );
          },
        );
      },
    );

    appointmentTypeController.dispose();
    locationController.dispose();
    notesController.dispose();
  }

  Future<void> _addDiagnosis() async {
    final diagnosis = _medicalHistoryController.text.trim();
    if (diagnosis.isEmpty) {
      return;
    }

    try {
      await _diagnosisService.addDiagnosis(widget.patientId, diagnosis);
      final updatedDiagnoses = await _diagnosisService.getDiagnoses(
        widget.patientId,
      );

      if (!mounted) return;

      setState(() {
        _diagnoses = updatedDiagnoses;
      });

      _medicalHistoryController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dijagnoza je uspješno sačuvana'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _addTherapy() async {
    final result = await _openTherapyTabDialog(
      initialName: _therapyController.text.trim(),
    );
    if (result != true || !mounted) return;
    _therapyController.clear();
    final updated = await _therapyService.getTherapies(widget.patientId);
    if (mounted) setState(() => _therapies = updated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDesktopLayout = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const DoctorNavBar(currentPage: 'patientManagement'),
          if (!isDesktopLayout && _patient != null) ...[
            _buildPatientHeader(),
            _buildTabBar(),
          ],
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null && _patient == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _errorMessage!,
                          style: const TextStyle(color: AppColors.error),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadPatientData,
                          child: Text(l10n.retry),
                        ),
                      ],
                    ),
                  )
                : isDesktopLayout
                ? _buildDesktopPodaciView(l10n)
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPodaciTab(l10n),
                      _buildTerapijeTab(),
                      _buildDijagnoseTab(),
                      _buildTerminiTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopPodaciView(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Breadcrumb(
            items: BreadcrumbHelpers.forPatientDetails(
              context,
              _patient?.fullName ?? '',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PatientBasicInfoSection(
                    firstNameController: _firstNameController,
                    selectedDateOfBirth: _selectedDateOfBirth,
                    onSelectDate:
                        ({
                          required context,
                          required initialDate,
                          required firstDate,
                          required lastDate,
                          required onDateSelected,
                        }) async {
                          await _selectDate(
                            context: context,
                            initialDate: initialDate,
                            firstDate: firstDate,
                            lastDate: lastDate,
                            onDateSelected: (date) {
                              _selectedDateOfBirth = date;
                              onDateSelected(date);
                            },
                          );
                        },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PatientContactSection(
                    phoneController: _phoneController,
                    emailController: _emailController,
                    addressController: _addressController,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PatientPhysicalInfoSection(
                    heightController: _heightController,
                    weightController: _weightController,
                    selectedBloodType: _selectedBloodType,
                    selectedGender: _selectedGender,
                    onBloodTypeChanged: (value) =>
                        setState(() => _selectedBloodType = value),
                    onGenderChanged: (value) => setState(
                      () => _selectedGender = _normalizeGenderForApi(value),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PatientMedicalInfoSection(
                    medicalHistoryController: _medicalHistoryController,
                    previousDiagnoses: _diagnoses,
                    previousTherapies: _therapies,
                    therapyController: _therapyController,
                    onAddDiagnosisPressed: _addDiagnosis,
                    onAddTherapyPressed: _addTherapy,
                    selectedNextAppointment: _selectedNextAppointment,
                    onSelectDate:
                        ({
                          required context,
                          required initialDate,
                          required firstDate,
                          required lastDate,
                          required onDateSelected,
                        }) async {
                          await _selectDate(
                            context: context,
                            initialDate: initialDate,
                            firstDate: firstDate,
                            lastDate: lastDate,
                            onDateSelected: (date) {
                              _selectedNextAppointment = date;
                              onDateSelected(date);
                            },
                          );
                        },
                    onAppointmentsPressed: _openAppointmentsModal,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Checkbox(
                        value: _isActive,
                        onChanged: (value) =>
                            setState(() => _isActive = value ?? true),
                        activeColor: AppColors.primary,
                      ),
                      Text(
                        l10n.active,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        _errorMessage!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _savePatient,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.textOnPrimary,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              l10n.save.toUpperCase(),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: AppColors.textOnPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientHeader() {
    final patient = _patient!;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.accentLight,
            child: Text(
              patient.firstName.isNotEmpty
                  ? patient.firstName[0].toUpperCase()
                  : '?',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patient.fullName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  patient.email,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Chip(
            label: Text(patient.isActive ? 'Aktivan' : 'Neaktivan'),
            backgroundColor: patient.isActive
                ? AppColors.success.withValues(alpha: 0.12)
                : AppColors.textSecondary.withValues(alpha: 0.12),
            labelStyle: TextStyle(
              color: patient.isActive
                  ? AppColors.success
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: AppColors.surface,
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppColors.primary,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        tabs: const [
          Tab(text: 'Podaci'),
          Tab(text: 'Terapije'),
          Tab(text: 'Dijagnoze'),
          Tab(text: 'Termini'),
        ],
      ),
    );
  }

  Widget _buildPodaciTab(AppLocalizations l10n) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Breadcrumb(
            items: BreadcrumbHelpers.forPatientDetails(
              context,
              _patient?.fullName ?? '',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PatientBasicInfoSection(
                    firstNameController: _firstNameController,
                    selectedDateOfBirth: _selectedDateOfBirth,
                    onSelectDate:
                        ({
                          required context,
                          required initialDate,
                          required firstDate,
                          required lastDate,
                          required onDateSelected,
                        }) async {
                          await _selectDate(
                            context: context,
                            initialDate: initialDate,
                            firstDate: firstDate,
                            lastDate: lastDate,
                            onDateSelected: (date) {
                              _selectedDateOfBirth = date;
                              onDateSelected(date);
                            },
                          );
                        },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PatientContactSection(
                    phoneController: _phoneController,
                    emailController: _emailController,
                    addressController: _addressController,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PatientPhysicalInfoSection(
                    heightController: _heightController,
                    weightController: _weightController,
                    selectedBloodType: _selectedBloodType,
                    selectedGender: _selectedGender,
                    onBloodTypeChanged: (value) =>
                        setState(() => _selectedBloodType = value),
                    onGenderChanged: (value) => setState(
                      () => _selectedGender = _normalizeGenderForApi(value),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Checkbox(
                        value: _isActive,
                        onChanged: (value) =>
                            setState(() => _isActive = value ?? true),
                        activeColor: AppColors.primary,
                      ),
                      Text(
                        l10n.active,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        _errorMessage!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _savePatient,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.textOnPrimary,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              l10n.save.toUpperCase(),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: AppColors.textOnPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTerapijeTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.icon(
                onPressed: _addTherapyTab,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nova terapija'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _therapies.isEmpty
              ? const Center(
                  child: Text(
                    'Pacijent nema terapija.',
                    style: TextStyle(
                      color: Color(0xFF657385),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: _therapies.length,
                  itemBuilder: (context, index) =>
                      _buildTherapyCard(_therapies[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildTherapyCard(TherapyModel therapy) {
    final isMobileLayout = MediaQuery.of(context).size.width < 900;
    return Container(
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
                  therapy.therapyName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                if (isMobileLayout) ...[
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
                          color: Color(0xFF6B7280),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                ],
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
                if (therapy.endDate != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kraj terapije: ${_formatTherapyDate(therapy.endDate!)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF677381),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (therapy.frequency?.trim().isNotEmpty == true) ...[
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
                onTap: () => _editTherapyTab(therapy),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.edit, color: Color(0xFF2F9CFF), size: 22),
                ),
              ),
              InkWell(
                onTap: () => _deleteTherapyTab(therapy),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.delete, color: Color(0xFFE53935), size: 22),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTherapyDate(DateTime value) {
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

  Future<void> _addTherapyTab() async {
    final result = await _openTherapyTabDialog();
    if (result != true || !mounted) return;
    final updated = await _therapyService.getTherapies(widget.patientId);
    if (mounted) setState(() => _therapies = updated);
  }

  Future<void> _editTherapyTab(TherapyModel therapy) async {
    final result = await _openTherapyTabDialog(existing: therapy);
    if (result != true || !mounted) return;
    final updated = await _therapyService.getTherapies(widget.patientId);
    if (mounted) setState(() => _therapies = updated);
  }

  Future<void> _deleteTherapyTab(TherapyModel therapy) async {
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
            child: const Text('Odustani'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Obriši'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _therapyService.deleteTherapy(widget.patientId, therapy.id);
      final updated = await _therapyService.getTherapies(widget.patientId);
      if (mounted) setState(() => _therapies = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<bool?> _openTherapyTabDialog({
    TherapyModel? existing,
    String initialName = '',
  }) async {
    final nameController = TextEditingController(
      text: existing?.therapyName ?? initialName,
    );
    final instructionsController = TextEditingController(
      text: existing?.instructions ?? '',
    );
    final frequencyController = TextEditingController(
      text: existing?.frequency ?? '',
    );
    final dosageController = TextEditingController(
      text: existing?.dosage ?? '',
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
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Naziv terapije',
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
                        controller: instructionsController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Instrukcije',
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
                        controller: medicationInfoController,
                        maxLines: 3,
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
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Podsjetnik',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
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
                  child: const Text('Odustani'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final therapyName = nameController.text.trim();
                          if (therapyName.isEmpty) {
                            setDialogState(
                              () => error = 'Naziv terapije je obavezan.',
                            );
                            return;
                          }
                          setDialogState(() {
                            isSaving = true;
                            error = null;
                          });
                          try {
                            if (existing == null) {
                              await _therapyService.addTherapy(
                                widget.patientId,
                                therapyName,
                                diseaseType: diseaseType,
                                dosage: nullIfEmpty(dosageController.text),
                                instructions:
                                    instructionsController.text.trim().isEmpty
                                    ? null
                                    : instructionsController.text.trim(),
                                medicationInfo: nullIfEmpty(
                                  medicationInfoController.text,
                                ),
                                sideEffects: nullIfEmpty(
                                  sideEffectsController.text,
                                ),
                                frequency:
                                    frequencyController.text.trim().isEmpty
                                    ? null
                                    : frequencyController.text.trim(),
                                reminderTitle: nullIfEmpty(
                                  reminderTitleController.text,
                                ),
                                reminderMessage: nullIfEmpty(
                                  reminderMessageController.text,
                                ),
                                reminderTime: nullIfEmpty(reminderTime),
                                reminderEmailEnabled: reminderEmailEnabled,
                              );
                            } else {
                              await _therapyService.updateTherapy(
                                widget.patientId,
                                existing.id,
                                therapyName: therapyName,
                                diseaseType: diseaseType,
                                dosage: nullIfEmpty(dosageController.text),
                                instructions:
                                    instructionsController.text.trim().isEmpty
                                    ? null
                                    : instructionsController.text.trim(),
                                medicationInfo: nullIfEmpty(
                                  medicationInfoController.text,
                                ),
                                sideEffects: sideEffectsController.text.trim(),
                                frequency:
                                    frequencyController.text.trim().isEmpty
                                    ? null
                                    : frequencyController.text.trim(),
                                startDate: existing.startDate,
                                endDate: existing.endDate,
                                isActive: existing.isActive,
                                reminderTitle: nullIfEmpty(
                                  reminderTitleController.text,
                                ),
                                reminderMessage: nullIfEmpty(
                                  reminderMessageController.text,
                                ),
                                reminderTime: nullIfEmpty(reminderTime),
                                reminderEmailEnabled: reminderEmailEnabled,
                              );
                            }
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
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
                      : const Text('Sačuvaj'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    instructionsController.dispose();
    return result;
  }

  Future<void> _addDiagnosisTab() async {
    final controller = TextEditingController();
    final descriptionController = TextEditingController();
    DateTime diagnosedDate = DateTime.now();
    bool isActive = true;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        bool isSaving = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Nova dijagnoza'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        labelText: 'Naziv dijagnoze',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Opis'),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: diagnosedDate,
                          firstDate: DateTime(1990),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDialogState(() => diagnosedDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Datum dijagnoze',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                        child: Text(
                          DateFormat('dd.MM.yyyy').format(diagnosedDate),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktivna dijagnoza'),
                      value: isActive,
                      onChanged: (value) =>
                          setDialogState(() => isActive = value),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Odustani'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final text = controller.text.trim();
                          if (text.isEmpty) {
                            setDialogState(
                              () => error = 'Dijagnoza je obavezna.',
                            );
                            return;
                          }
                          setDialogState(() {
                            isSaving = true;
                            error = null;
                          });
                          try {
                            await _diagnosisService.addDiagnosis(
                              widget.patientId,
                              text,
                              description:
                                  descriptionController.text.trim().isEmpty
                                  ? null
                                  : descriptionController.text.trim(),
                              diagnosedDate: diagnosedDate,
                              isActive: isActive,
                            );
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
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
                      : const Text('Sačuvaj'),
                ),
              ],
            );
          },
        );
      },
    );
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      controller.dispose();
      descriptionController.dispose();
    });

    if (result == true) {
      final updated = await _diagnosisService.getDiagnoses(widget.patientId);
      if (!mounted) return;
      setState(() => _diagnoses = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dijagnoza je uspješno sačuvana'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Widget _buildDijagnoseTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.icon(
                onPressed: _addDiagnosisTab,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nova dijagnoza'),
              ),
            ],
          ),
        ),
        Expanded(child: _buildDiagnosesList()),
      ],
    );
  }

  Future<void> _toggleDiagnosisActive(DiagnosisModel diagnosis) async {
    try {
      await _diagnosisService.setDiagnosisActive(
        widget.patientId,
        diagnosis.id,
        !diagnosis.isActive,
      );
      final updated = await _diagnosisService.getDiagnoses(widget.patientId);
      if (!mounted) return;
      setState(() => _diagnoses = updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _buildDiagnosesList() {
    return _diagnoses.isEmpty
        ? const Center(
            child: Text(
              'Pacijent nema dijagnoza.',
              style: TextStyle(
                color: Color(0xFF657385),
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            itemCount: _diagnoses.length,
            itemBuilder: (context, index) {
              final d = _diagnoses[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDDE6F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            d.diagnosisName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _toggleDiagnosisActive(d),
                          child: Text(
                            d.isActive ? 'Prekini' : 'Aktiviraj',
                            style: TextStyle(
                              color: d.isActive ? Colors.red : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!d.isActive) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Neaktivna',
                        style: TextStyle(
                          color: Color(0xFF9AA3AC),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (d.description?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        d.description!,
                        style: const TextStyle(color: Color(0xFF657385)),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('dd.MM.yyyy').format(d.diagnosedDate),
                      style: const TextStyle(
                        color: Color(0xFF9AA3AC),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
  }

  Widget _buildTerminiTab() {
    final now = DateTime.now();
    final upcoming =
        _appointments.where((a) => a.appointmentDate.isAfter(now)).toList()
          ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));
    final past =
        _appointments.where((a) => !a.appointmentDate.isAfter(now)).toList()
          ..sort((a, b) => b.appointmentDate.compareTo(a.appointmentDate));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.icon(
                onPressed: _openAppointmentsModal,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novi termin'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _appointments.isEmpty
              ? const Center(
                  child: Text(
                    'Pacijent nema termina.',
                    style: TextStyle(
                      color: Color(0xFF657385),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    if (upcoming.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Predstojeći',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF5E6B78),
                          ),
                        ),
                      ),
                      ...upcoming.map(_buildAppointmentCard),
                      const SizedBox(height: 12),
                    ],
                    if (past.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Prošli',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF5E6B78),
                          ),
                        ),
                      ),
                      ...past.map(_buildAppointmentCard),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildAppointmentCard(AppointmentModel appointment) {
    final isPast = !appointment.appointmentDate.isAfter(DateTime.now());
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPast ? const Color(0xFFDDE6F0) : const Color(0xFFBBDEFB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.event,
                size: 16,
                color: isPast
                    ? const Color(0xFF9AA3AC)
                    : const Color(0xFF2F9CFF),
              ),
              const SizedBox(width: 6),
              Text(
                DateFormat(
                  'dd.MM.yyyy HH:mm',
                ).format(appointment.appointmentDate.toLocal()),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: isPast
                      ? const Color(0xFF9AA3AC)
                      : const Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Tip: ${appointment.appointmentType}'),
          Text('Status: ${appointment.status}'),
          if ((appointment.location ?? '').isNotEmpty)
            Text('Lokacija: ${appointment.location}'),
        ],
      ),
    );
  }
}
