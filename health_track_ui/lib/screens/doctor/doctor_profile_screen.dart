import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/doctor_profile_model.dart';
import '../../models/doctor_profile_update_request.dart';
import '../../providers/auth_provider.dart';
import '../../services/patient_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/doctor_navbar.dart';
import '../../widgets/form_label.dart';

class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({super.key});

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  final PatientService _patientService = PatientService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _specializationController =
      TextEditingController();
  final TextEditingController _departmentController = TextEditingController();

  DoctorProfileModel? _profile;
  DateTime? _dateOfBirth;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _specializationController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await _patientService.getMyDoctorProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _firstNameController.text = profile.firstName;
        _lastNameController.text = profile.lastName;
        _addressController.text = profile.address ?? '';
        _phoneController.text = profile.phoneNumber ?? '';
        _specializationController.text = profile.specialization;
        _departmentController.text = profile.department;
        _dateOfBirth =
            profile.dateOfBirth.year < 1900 ||
                profile.dateOfBirth.isAfter(DateTime.now())
            ? null
            : profile.dateOfBirth;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _selectDateOfBirth() async {
    final today = DateTime.now();
    final currentBirthDate = _dateOfBirth;
    final selected = await showDatePicker(
      context: context,
      initialDate:
          currentBirthDate == null ||
              currentBirthDate.year < 1900 ||
              currentBirthDate.isAfter(today)
          ? DateTime(today.year - 30, today.month, today.day)
          : currentBirthDate,
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (selected != null) {
      setState(() => _dateOfBirth = selected);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() ||
        _dateOfBirth == null ||
        _profile == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final profile = await _patientService.updateMyDoctorProfile(
        DoctorProfileUpdateRequest(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          dateOfBirth: DateTime(
            _dateOfBirth!.year,
            _dateOfBirth!.month,
            _dateOfBirth!.day,
          ),
          address: _optionalValue(_addressController.text),
          phoneNumber: _optionalValue(_phoneController.text),
          specialization: _specializationController.text.trim(),
          department: _departmentController.text.trim(),
        ),
      );
      if (!mounted) return;
      await Provider.of<AuthProvider>(
        context,
        listen: false,
      ).updateCurrentUserName(
        firstName: profile.firstName,
        lastName: profile.lastName,
        specialization: profile.specialization,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).profileUpdated)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  String? _optionalValue(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const DoctorNavBar(currentPage: 'profile'),
      body: _buildBody(l10n),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(onPressed: _loadProfile, child: Text(l10n.retry)),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.myProfile,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FormLabel(text: l10n.firstName),
                    CustomTextField(
                      controller: _firstNameController,
                      validator: (value) => value == null || value.trim().isEmpty
                          ? l10n.firstNameRequired
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.lastName),
                    CustomTextField(
                      controller: _lastNameController,
                      validator: (value) => value == null || value.trim().isEmpty
                          ? l10n.lastNameRequired
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.dateOfBirth),
                    FormField<DateTime>(
                      initialValue: _dateOfBirth,
                      validator: (value) =>
                          value == null ? l10n.selectDateOfBirth : null,
                      builder: (field) => InkWell(
                        onTap: () async {
                          await _selectDateOfBirth();
                          field.didChange(_dateOfBirth);
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ).copyWith(
                            errorText: field.errorText,
                            suffixIcon: const Icon(
                              Icons.calendar_today_outlined,
                            ),
                          ),
                          child: Text(
                            _dateOfBirth == null
                                ? l10n.selectDate
                                : DateFormat.yMMMd(
                                    l10n.localeName,
                                  ).format(_dateOfBirth!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.email),
                    TextFormField(
                      initialValue: _profile!.email,
                      readOnly: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.phoneNumber),
                    CustomTextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.address),
                    CustomTextField(controller: _addressController),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.specialization),
                    CustomTextField(controller: _specializationController),
                    const SizedBox(height: AppSpacing.md),
                    FormLabel(text: l10n.department),
                    CustomTextField(controller: _departmentController),
                    const SizedBox(height: AppSpacing.lg),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : _saveProfile,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(l10n.save),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
