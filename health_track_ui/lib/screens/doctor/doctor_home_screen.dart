import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/patient_model.dart';
import '../../services/patient_service.dart';
import '../../utils/app_routes.dart';
import '../../widgets/doctor_bottom_navbar.dart';
import '../../widgets/doctor_navbar.dart';
import '../../utils/app_theme.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  final _patientService = PatientService();

  List<PatientModel> _patients = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _initials(String firstName, String lastName) {
    final parts = '$firstName $lastName'
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _editPatient(PatientModel patient) async {
    final result = await Navigator.pushNamed(
      context,
      AppRoutes.doctorPatientDetails,
      arguments: patient.id,
    );
    if (result == true) {
      _loadPatients();
    }
  }

  Future<void> _togglePatientStatus(PatientModel patient) async {
    final action = patient.isActive ? 'deaktivirati' : 'aktivirati';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          '${patient.isActive ? 'Deaktiviraj' : 'Aktiviraj'} pacijenta',
        ),
        content: Text('Da li želite $action pacijenta ${patient.fullName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Odustani'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(patient.isActive ? 'Deaktiviraj' : 'Aktiviraj'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _patientService.togglePatientStatus(patient);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            patient.isActive
                ? 'Pacijent je deaktiviran.'
                : 'Pacijent je aktiviran.',
          ),
        ),
      );
      _loadPatients();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final patients = await _patientService.getPatients();
      if (mounted) {
        setState(() {
          _patients = patients;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final l10n = AppLocalizations.of(context);
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final specialization = (user.specialization ?? '').trim();
    final isMobileLayout = MediaQuery.of(context).size.width < 900;

    return Scaffold(
      appBar: const DoctorNavBar(currentPage: 'home'),
      bottomNavigationBar: isMobileLayout
          ? const DoctorBottomNavBar(currentPage: 'home')
          : null,
      body: RefreshIndicator(
        onRefresh: _loadPatients,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      child: Text(
                        _initials(user.firstName, user.lastName),
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dr. ${user.firstName} ${user.lastName}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            specialization.isNotEmpty
                                ? '${l10n.specialization}: $specialization'
                                : '${l10n.specialization}: -',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.myPatients,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadPatients,
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              )
            else if (_patients.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(l10n.noPatients),
                ),
              )
            else
              ..._patients.map(
                (patient) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => _editPatient(patient),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.accentLight,
                      child: Text(
                        _initials(patient.firstName, patient.lastName),
                        style: const TextStyle(color: AppColors.primary),
                      ),
                    ),
                    title: Text(patient.fullName),
                    subtitle: Text(
                      patient.phoneNumber?.isNotEmpty == true
                          ? '${patient.email} • ${patient.phoneNumber}'
                          : patient.email,
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Akcije za pacijenta',
                      onSelected: (action) {
                        if (action == 'edit') {
                          _editPatient(patient);
                        } else if (action == 'status') {
                          _togglePatientStatus(patient);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Uredi pacijenta'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'status',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.person_off_outlined),
                            title: Text(
                              patient.isActive
                                  ? 'Deaktiviraj pacijenta'
                                  : 'Aktiviraj pacijenta',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
