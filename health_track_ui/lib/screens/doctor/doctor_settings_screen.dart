import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../utils/app_routes.dart';
import '../../utils/app_theme.dart';
import '../../widgets/doctor_navbar.dart';
import '../../widgets/language_switcher.dart';

class DoctorSettingsScreen extends StatefulWidget {
  final bool embedded;
  const DoctorSettingsScreen({super.key, this.embedded = false});

  @override
  State<DoctorSettingsScreen> createState() => _DoctorSettingsScreenState();
}

class _DoctorSettingsScreenState extends State<DoctorSettingsScreen> {
  final AuthService _authService = AuthService();
  final _passwordCodeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isSaving = false;
  bool _passwordCodeSent = false;
  bool _notificationsEnabled = true;

  @override
  void dispose() {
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
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePassword() async {
    final code = _passwordCodeController.text.trim();
    final next = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;

    if (code.length != 8 || next.length < 6 || next != confirm) {
      _showMessage(
        'Unesite važeći kod iz emaila, lozinku od najmanje 6 znakova i ispravnu potvrdu.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _authService.confirmPasswordChange(code: code, newPassword: next);
      if (!mounted) return;
      _passwordCodeController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      setState(() => _passwordCodeSent = false);
      _showMessage('Lozinka je uspješno promijenjena.');
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceAll('Exception: ', ''));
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
    await Provider.of<AuthProvider>(context, listen: false).logout();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final content = SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Postavke',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Upravljajte sigurnošću računa i preferencama aplikacije.',
              ),
              const SizedBox(height: 24),
              _SettingsCard(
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
                          label: Text(
                            _isSaving ? 'Čuvanje...' : 'Promijeni lozinku',
                          ),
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
              const SizedBox(height: 16),
              _SettingsCard(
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
                      title: const Text('Obavijesti'),
                      subtitle: const Text(
                        'Primajte obavijesti o terminima i promjenama.',
                      ),
                      value: _notificationsEnabled,
                      onChanged: (value) =>
                          setState(() => _notificationsEnabled = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SettingsCard(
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
          ),
        ),
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const DoctorNavBar(currentPage: 'settings'),
      body: content,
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
}

class _SettingsCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SettingsCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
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
}
