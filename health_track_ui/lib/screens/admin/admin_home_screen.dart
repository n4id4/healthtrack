import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/logout.dart';
import '../../widgets/language_switcher.dart';
import '../../utils/app_theme.dart';
import 'admin_users_screen.dart';
import 'admin_medications_screen.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final l10n = AppLocalizations.of(context);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.adminPanel),
        actions: [
          const LanguageSwitcher(),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => logoutAndNavigate(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            child: Text(
                              user.firstName[0] + user.lastName[0],
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${user.firstName} ${user.lastName}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                                Text(
                                  user.email,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 4),
                                Chip(
                                  label: Text(user.role),
                                  backgroundColor: AppColors.accentLight,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                l10n.adminPanel,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 736),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 600
                        ? 4
                        : constraints.maxWidth >= 320
                        ? 2
                        : 1;
                    final width =
                        (constraints.maxWidth - 16 * (columns - 1)) / columns;
                    final bs =
                        Localizations.localeOf(context).languageCode == 'bs';
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        _menuCard(
                          context,
                          width,
                          Icons.people,
                          l10n.users,
                          l10n.usersManagement,
                          const AdminUsersScreen(),
                        ),
                        _menuCard(
                          context,
                          width,
                          Icons.medical_services,
                          l10n.doctors,
                          l10n.doctorsManagement,
                          const AdminUsersScreen(initialRole: 'Doctor'),
                        ),
                        _menuCard(
                          context,
                          width,
                          Icons.person,
                          l10n.patients,
                          l10n.patientsManagement,
                          const AdminUsersScreen(initialRole: 'Patient'),
                        ),
                        _menuCard(
                          context,
                          width,
                          Icons.medication,
                          bs ? 'Lijekovi' : 'Medications',
                          bs ? 'Šifarnik lijekova' : 'Medication catalog',
                          const AdminMedicationsScreen(),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context,
    double width,
    IconData icon,
    String title,
    String subtitle,
    Widget target,
  ) {
    return SizedBox(
      width: width,
      height: width > 220 * MediaQuery.textScalerOf(context).scale(1)
          ? width
          : 220 * MediaQuery.textScalerOf(context).scale(1),
      child: _buildMenuCard(
        context,
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => target)),
      ),
    );
  }

  Widget _buildMenuCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 48, color: Theme.of(context).primaryColor),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
