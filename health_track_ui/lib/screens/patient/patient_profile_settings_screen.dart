import 'package:flutter/material.dart';
import '../../utils/logout.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../enums/blood_type.dart';
import '../../enums/gender.dart';
import '../../l10n/app_localizations.dart';
import '../../models/patient_model.dart';
import '../../models/patient_update_request.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/patient_service.dart';
import '../../services/notification_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/form_label.dart';
import '../../widgets/language_switcher.dart';

class PatientProfileSettingsScreen extends StatefulWidget {
  const PatientProfileSettingsScreen({
    super.key,
    this.patientService,
    this.notificationService,
  });

  final PatientService? patientService;
  final NotificationService? notificationService;

  @override
  State<PatientProfileSettingsScreen> createState() =>
      _PatientProfileSettingsScreenState();
}

class _PatientProfileSettingsScreenState
    extends State<PatientProfileSettingsScreen> {
  late final PatientService _patientService =
      widget.patientService ?? PatientService();
  late final NotificationService _notificationService =
      widget.notificationService ?? NotificationService();
  final AuthService _authService = AuthService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _emergencyContactController =
      TextEditingController();
  final TextEditingController _passwordCodeController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  PatientModel? _profile;
  DateTime? _dateOfBirth;
  String? _gender;
  String? _bloodType;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _passwordCodeSent = false;
  bool? _notificationsEnabled;
  bool _isSavingNotificationPreference = false;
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
    _phoneController.dispose();
    _addressController.dispose();
    _emergencyContactController.dispose();
    _passwordCodeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _requestPasswordCode() async {
    setState(() => _isSaving = true);
    try {
      await _authService.requestPasswordChangeCode();
      if (!mounted) return;
      setState(() => _passwordCodeSent = true);
      _showMessage('Verifikacijski kod poslan je na vaš email.');
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePassword() async {
    final code = _passwordCodeController.text.trim();
    final newPassword = _newPasswordController.text;
    if (code.length != 8 ||
        newPassword.length < 6 ||
        newPassword != _confirmPasswordController.text) {
      _showMessage(
        'Unesite važeći kod iz emaila, lozinku od najmanje 6 znakova i ispravnu potvrdu.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _authService.confirmPasswordChange(
        code: code,
        newPassword: newPassword,
      );
      if (!mounted) return;
      await finishPasswordChange(context);
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _logout() async {
    await logoutAndNavigate(context);
  }

  Widget _settingsCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: 10),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildAccountSettings(AppLocalizations l10n) {
    return Column(
      children: [
        _settingsCard(
          title: 'Sigurnost računa',
          icon: Icons.lock_outline,
          child: Column(
            children: [
              if (!_passwordCodeSent) ...[
                const Text(
                  'Za promjenu lozinke poslat ćemo jednokratni kod na email vašeg računa.',
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _requestPasswordCode,
                    icon: const Icon(Icons.email_outlined),
                    label: Text(
                      _isSaving ? 'Slanje...' : 'Pošalji kod na email',
                    ),
                  ),
                ),
              ] else ...[
                _passwordField(
                  'Kod iz emaila',
                  _passwordCodeController,
                  obscureText: false,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                ),
                const SizedBox(height: 12),
                _passwordField('Nova lozinka', _newPasswordController),
                const SizedBox(height: 12),
                _passwordField(
                  'Potvrdi novu lozinku',
                  _confirmPasswordController,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _changePassword,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_isSaving ? 'Čuvanje...' : 'Promijeni lozinku'),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isSaving ? null : _requestPasswordCode,
                    child: const Text('Pošalji kod ponovo'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _settingsCard(
          title: 'Preferencije',
          icon: Icons.tune,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.language),
                title: Text(l10n.language),
                trailing: const LanguageSwitcher(),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.notifications_outlined),
                title: Text(Localizations.localeOf(context).languageCode == 'bs'
                    ? 'Obavijesti'
                    : 'Notifications'),
                subtitle: Text(
                  Localizations.localeOf(context).languageCode == 'bs'
                      ? 'Nove obavijesti u aplikaciji. E-mail postavke se ne mijenjaju.'
                      : 'New in-app notifications. Email settings are unchanged.',
                ),
                value: _notificationsEnabled ?? false,
                onChanged:
                    _notificationsEnabled == null ||
                        _isSavingNotificationPreference
                    ? null
                    : _saveNotificationPreference,
              ),
              if (_notificationsEnabled == null)
                TextButton(
                  onPressed: _isSavingNotificationPreference
                      ? null
                      : _loadNotificationPreference,
                  child: Text(Localizations.localeOf(context).languageCode == 'bs'
                      ? 'Učitaj postavku obavijesti'
                      : 'Load notification preference'),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _settingsCard(
          title: 'Sesija',
          icon: Icons.logout,
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: Text(l10n.logout),
            ),
          ),
        ),
      ],
    );
  }

  Widget _passwordField(
    String label,
    TextEditingController controller, {
    bool obscureText = true,
    TextInputType? keyboardType,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.key_outlined),
        border: const OutlineInputBorder(),
      ),
    );
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await _patientService.getMyProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _firstNameController.text = profile.firstName;
        _lastNameController.text = profile.lastName;
        _phoneController.text = profile.phoneNumber ?? '';
        _addressController.text = profile.address ?? '';
        _emergencyContactController.text = profile.emergencyContact ?? '';
        _dateOfBirth =
            profile.dateOfBirth.year < 1900 ||
                profile.dateOfBirth.isAfter(DateTime.now())
            ? null
            : profile.dateOfBirth;
        _gender = _normalizeGender(profile.gender);
        _bloodType = _normalizeBloodType(profile.bloodType);
        _isLoading = false;
      });
      await _loadNotificationPreference();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadNotificationPreference() async {
    setState(() => _isSavingNotificationPreference = true);
    try {
      final enabled = await _notificationService.getPatientPreference();
      if (mounted) setState(() => _notificationsEnabled = enabled);
    } catch (error) {
      if (mounted)
        _showMessage(
          '${Localizations.localeOf(context).languageCode == 'bs' ? 'Postavku obavijesti nije moguće učitati' : 'Could not load notification preference'}: ${error.toString().replaceAll('Exception: ', '')}',
        );
    } finally {
      if (mounted) setState(() => _isSavingNotificationPreference = false);
    }
  }

  Future<void> _saveNotificationPreference(bool enabled) async {
    setState(() => _isSavingNotificationPreference = true);
    try {
      final saved = await _notificationService.setPatientPreference(enabled);
      if (mounted) setState(() => _notificationsEnabled = saved);
    } catch (error) {
      if (mounted)
        _showMessage(
          '${Localizations.localeOf(context).languageCode == 'bs' ? 'Postavku obavijesti nije moguće sačuvati' : 'Could not save notification preference'}: ${error.toString().replaceAll('Exception: ', '')}',
        );
    } finally {
      if (mounted) setState(() => _isSavingNotificationPreference = false);
    }
  }

  String? _normalizeGender(String? value) {
    final normalized = value?.trim().toUpperCase();
    if (normalized == 'M' || normalized == 'MALE' || normalized == 'MUSKI') {
      return Gender.male.value;
    }
    if (normalized == 'F' ||
        normalized == 'FEMALE' ||
        normalized == 'WOMAN' ||
        normalized == 'ZENSKI' ||
        normalized == 'ŽENSKI') {
      return Gender.female.value;
    }
    if (normalized == 'O' || normalized == 'OTHER' || normalized == 'OSTALO') {
      return Gender.other.value;
    }
    return null;
  }

  String? _normalizeBloodType(String? value) {
    final normalized = value?.trim().toUpperCase();
    if (BloodType.values.any((type) => type.value == normalized)) {
      return normalized;
    }
    return null;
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
          ? DateTime(today.year - 18, today.month, today.day)
          : currentBirthDate,
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (selected != null) {
      setState(() => _dateOfBirth = selected);
    }
  }

  Future<void> _saveProfile() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_dateOfBirth == null || _profile == null) return;

    setState(() => _isSaving = true);
    try {
      final updatedProfile = await _patientService.updateMyProfile(
        PatientUpdateRequest(
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          dateOfBirth: DateTime(
            _dateOfBirth!.year,
            _dateOfBirth!.month,
            _dateOfBirth!.day,
          ),
          address: _optionalValue(_addressController.text),
          gender: _gender!,
          emergencyContact: _optionalValue(_emergencyContactController.text),
          bloodType: _bloodType,
          phoneNumber: _phoneController.text.trim(),
          isActive: _profile!.isActive,
        ),
      );
      if (!mounted) return;
      await Provider.of<AuthProvider>(
        context,
        listen: false,
      ).updateCurrentUserName(
        firstName: updatedProfile.firstName,
        lastName: updatedProfile.lastName,
      );
      if (!mounted) return;
      setState(() {
        _profile = updatedProfile;
        _isSaving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.profileUpdated)));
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

  InputDecoration _dropdownDecoration(String hint) => InputDecoration(
    hintText: hint,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide(color: AppColors.primary, width: 2),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: Text(l10n.logout),
            ),
          ],
        ),
      );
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
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: Text(l10n.logout),
              ),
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
          child: Column(
            children: [
              Card(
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
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? l10n.firstNameRequired
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FormLabel(text: l10n.lastName),
                        CustomTextField(
                          controller: _lastNameController,
                          validator: (value) =>
                              value == null || value.trim().isEmpty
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
                              decoration: _dropdownDecoration(l10n.selectDate)
                                  .copyWith(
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
                        FormLabel(text: l10n.phoneNumber),
                        CustomTextField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FormLabel(text: l10n.address),
                        CustomTextField(controller: _addressController),
                        const SizedBox(height: AppSpacing.md),
                        FormLabel(text: l10n.emergencyContact),
                        CustomTextField(
                          controller: _emergencyContactController,
                          hintText: l10n.emergencyContactOptional,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FormLabel(text: l10n.gender),
                        DropdownButtonFormField<String>(
                          initialValue: _gender,
                          decoration: _dropdownDecoration(l10n.selectGender),
                          validator: (value) =>
                              value == null ? l10n.selectGender : null,
                          items: [
                            DropdownMenuItem(
                              value: Gender.male.value,
                              child: Text(l10n.male),
                            ),
                            DropdownMenuItem(
                              value: Gender.female.value,
                              child: Text(l10n.female),
                            ),
                            DropdownMenuItem(
                              value: Gender.other.value,
                              child: Text(l10n.other),
                            ),
                          ],
                          onChanged: (value) => setState(() => _gender = value),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FormLabel(text: l10n.bloodType),
                        DropdownButtonFormField<String>(
                          initialValue: _bloodType,
                          decoration: _dropdownDecoration(l10n.selectBloodType),
                          items: BloodType.values
                              .map(
                                (type) => DropdownMenuItem(
                                  value: type.value,
                                  child: Text(type.value),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _bloodType = value),
                        ),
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
              const SizedBox(height: AppSpacing.md),
              _buildAccountSettings(l10n),
            ],
          ),
        ),
      ),
    );
  }
}
