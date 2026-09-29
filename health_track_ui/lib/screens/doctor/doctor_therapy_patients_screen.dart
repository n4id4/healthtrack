import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/patient_model.dart';
import '../../services/patient_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/doctor_bottom_navbar.dart';
import '../../widgets/doctor_navbar.dart';
import 'doctor_patient_therapies_screen.dart';

class DoctorTherapyPatientsScreen extends StatefulWidget {
  const DoctorTherapyPatientsScreen({super.key});

  @override
  State<DoctorTherapyPatientsScreen> createState() =>
      _DoctorTherapyPatientsScreenState();
}

class _DoctorTherapyPatientsScreenState
    extends State<DoctorTherapyPatientsScreen> {
  final PatientService _patientService = PatientService();

  bool _isLoading = true;
  String? _errorMessage;
  List<PatientModel> _patients = const [];

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final patients = await _patientService.getPatients();
      if (!mounted) {
        return;
      }

      setState(() {
        _patients = patients;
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

  String _buildInitials(PatientModel patient) {
    final first = patient.firstName.trim();
    final last = patient.lastName.trim();

    final firstChar = first.isEmpty ? '' : first.substring(0, 1).toUpperCase();
    final lastChar = last.isEmpty ? '' : last.substring(0, 1).toUpperCase();

    if (firstChar.isEmpty && lastChar.isEmpty) {
      return '?';
    }

    return '$firstChar$lastChar';
  }

  @override
  Widget build(BuildContext context) {
    final isMobileLayout = MediaQuery.of(context).size.width < 900;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F8FC),
      appBar: const DoctorNavBar(currentPage: 'patients'),
      bottomNavigationBar: isMobileLayout
          ? const DoctorBottomNavBar(currentPage: 'therapies')
          : null,
      body: RefreshIndicator(
        onRefresh: _loadPatients,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Text(
              l10n.therapies,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.myPatients,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF6B7684),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
                ),
              )
            else if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE1E8EF)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Greška pri učitavanju pacijenata',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(_errorMessage!),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _loadPatients,
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              )
            else if (_patients.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE1E8EF)),
                ),
                child: Text(l10n.noPatients),
              )
            else
              ..._patients.map((patient) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFDCE5EE)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x140E243B),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DoctorPatientTherapiesScreen(
                              patientId: patient.id,
                              patientName: patient.fullName,
                            ),
                          ),
                        );
                      },
                      leading: CircleAvatar(
                        backgroundColor: AppColors.accentLight,
                        child: Text(
                          _buildInitials(patient),
                          style: const TextStyle(color: AppColors.primary),
                        ),
                      ),
                      title: Text(
                        patient.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        patient.phoneNumber?.isNotEmpty == true
                            ? '${patient.email} • ${patient.phoneNumber}'
                            : patient.email,
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF9AA7B5),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
