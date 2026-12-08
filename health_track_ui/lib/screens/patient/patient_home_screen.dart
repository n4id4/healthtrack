import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../models/diagnosis_model.dart';
import '../../models/patient_parameter_reading_model.dart';
import '../../services/appointment_service.dart';
import '../../services/diagnosis_service.dart';
import '../../services/patient_parameter_service.dart';
import '../../utils/app_routes.dart';
import 'parameter_detail_screen.dart';
import 'heart_risk_screen.dart';
import 'patient_appointments_screen.dart';
import 'patient_journal_screen.dart';
import 'patient_notifications_screen.dart';
import 'patient_therapies_screen.dart';
import 'patient_profile_settings_screen.dart';
import '../../widgets/language_switcher.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  final PatientParameterService _parameterService = PatientParameterService();
  final AppointmentService _appointmentService = AppointmentService();
  final DiagnosisService _diagnosisService = DiagnosisService();

  int _currentTabIndex = 1;
  String? _recordsView;
  bool _isLoading = true;
  String? _errorMessage;
  List<PatientParameterReadingModel> _readings = const [];
  List<AppointmentModel> _appointments = const [];
  List<DiagnosisModel> _diagnoses = const [];
  bool _isLoadingDiagnoses = false;
  String? _diagnosesError;
  bool _showActiveDiagnoses = true;
  bool _showFinishedDiagnoses = true;

  @override
  void initState() {
    super.initState();
    _loadLatestParameters();
    _loadAppointments();
    _loadDiagnoses();
  }

  Future<void> _loadDiagnoses() async {
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUser?.userId;
    if (userId == null || userId.isEmpty) return;

    setState(() {
      _isLoadingDiagnoses = true;
      _diagnosesError = null;
    });

    try {
      final diagnoses = await _diagnosisService.getDiagnoses(userId);
      if (!mounted) return;
      setState(() {
        _diagnoses = diagnoses;
        _isLoadingDiagnoses = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _diagnosesError = e.toString().replaceAll('Exception: ', '');
        _isLoadingDiagnoses = false;
      });
    }
  }

  Future<void> _loadAppointments() async {
    final userId = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).currentUser?.userId;
    if (userId == null || userId.isEmpty) return;

    try {
      final appointments = await _appointmentService.getAppointments(userId);
      if (!mounted) return;
      setState(() => _appointments = appointments);
    } catch (_) {
      // The home overview remains useful when appointments are unavailable.
    }
  }

  Future<void> _loadLatestParameters() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final readings = await _parameterService.getLatestParameterReadings();
      if (!mounted) {
        return;
      }

      setState(() {
        _readings = readings;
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

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final tabs = IndexedStack(
      index: _currentTabIndex,
      children: [
        _buildHomeOverview(context),
        _buildParameterOverview(context),
        const PatientTherapiesScreen(),
        const PatientAppointmentsScreen(),
        _buildRecordsTab(context),
        const PatientNotificationsScreen(),
        const PatientProfileSettingsScreen(),
      ],
    );

    void selectTab(int index) {
      setState(() {
        if (index == 4 && _currentTabIndex == 4) {
          _recordsView = null;
        }
        _currentTabIndex = index;
      });
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: const Color(0xFFF3F8FC),
            body: Column(
              children: [
                _PatientTopNavBar(
                  currentIndex: _currentTabIndex,
                  onChanged: selectTab,
                  onLogout: () async {
                    await authProvider.logout();
                    if (!context.mounted) return;
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
                  },
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: tabs,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF3F8FC),
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                tabs,
                Positioned(
                  top: 0,
                  right: 8,
                  child: IconButton(
                    tooltip: AppLocalizations.of(context).settings,
                    onPressed: () => selectTab(6),
                    icon: const Icon(
                      Icons.settings_outlined,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _PatientBottomNavBar(
            currentIndex: _currentTabIndex,
            onChanged: selectTab,
          ),
        );
      },
    );
  }

  Widget _buildHomeOverview(BuildContext context) {
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    final firstName = user?.firstName.trim();
    final nextAppointment =
        _appointments
            .where(
              (appointment) =>
                  appointment.appointmentDate.isAfter(DateTime.now()) &&
                  appointment.status.toLowerCase() != 'otkazano',
            )
            .toList()
          ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));

    return RefreshIndicator(
      onRefresh: () async {
        await _loadLatestParameters();
        await _loadAppointments();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Text(
            'Dobro došli${firstName?.isNotEmpty == true ? ', $firstName' : ''}',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pratite svoje zdravlje na jednom mjestu.',
            style: TextStyle(color: Color(0xFF718096), fontSize: 15),
          ),
          const SizedBox(height: 20),
          _HomeSectionCard(
            icon: Icons.calendar_month_outlined,
            title: 'Sljedeći termin',
            actionLabel: 'Otvori kalendar',
            onAction: () => setState(() => _currentTabIndex = 3),
            child: nextAppointment.isEmpty
                ? const Text(
                    'Nemate zakazanih budućih termina.',
                    style: TextStyle(color: Color(0xFF667085)),
                  )
                : _AppointmentSummary(appointment: nextAppointment.first),
          ),
          const SizedBox(height: 14),
          const Text(
            'Brzi pristup',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.monitor_heart_outlined,
                  label: 'Mjerenja',
                  onTap: () => setState(() => _currentTabIndex = 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickAction(
                  icon: Icons.medical_services_outlined,
                  label: 'Terapije',
                  onTap: () => setState(() => _currentTabIndex = 2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _HomeSectionCard(
            icon: Icons.insights_outlined,
            title: 'Zdravstveni pregled',
            actionLabel: 'Pregledaj mjerenja',
            onAction: () => setState(() => _currentTabIndex = 1),
            child: Text(
              _readings.isEmpty
                  ? 'Još nemate zabilježenih mjerenja.'
                  : 'Imate ${_readings.length} zabilježenih mjerenja.',
              style: const TextStyle(color: Color(0xFF667085)),
            ),
          ),
          const SizedBox(height: 14),
          _HomeSectionCard(
            icon: Icons.favorite_outline,
            title: 'Zdravlje srca',
            actionLabel: 'Otvori procjenu',
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HeartRiskScreen()),
            ),
            child: const Text(
              'Istraživačka procjena desetogodišnjeg rizika od koronarne '
              'bolesti srca.',
              style: TextStyle(color: Color(0xFF667085)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordsTab(BuildContext context) {
    if (_recordsView == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        children: [
          Text(
            'Zapisi',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 18),
          _QuickAction(
            icon: Icons.description_outlined,
            label: AppLocalizations.of(context).medicalHistory,
            onTap: () => setState(() => _recordsView = 'history'),
          ),
          const SizedBox(height: 12),
          _QuickAction(
            icon: Icons.menu_book_outlined,
            label: 'Dnevnik',
            onTap: () => setState(() => _recordsView = 'journal'),
          ),
        ],
      );
    }

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () => setState(() => _recordsView = null),
            icon: const Icon(Icons.chevron_left, color: Color(0xFF2E7FEA)),
          ),
        ),
        Expanded(
          child: _recordsView == 'journal'
              ? const HealthJournalScreen()
              : _buildMedicalHistoryTab(context),
        ),
      ],
    );
  }

  Widget _buildMedicalHistoryTab(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = _diagnoses.where((d) => d.isActive).toList()
      ..sort((a, b) => b.diagnosedDate.compareTo(a.diagnosedDate));
    final finished = _diagnoses.where((d) => !d.isActive).toList()
      ..sort((a, b) => b.diagnosedDate.compareTo(a.diagnosedDate));

    return RefreshIndicator(
      onRefresh: _loadDiagnoses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        children: [
          Text(
            l10n.medicalHistory,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 14),
          if (_isLoadingDiagnoses)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_diagnosesError != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFDDE8F4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Greška pri učitavanju historije',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(_diagnosesError!),
                ],
              ),
            )
          else ...[
            _DiagnosisSectionHeader(
              title: 'Trenutno aktivno (${active.length})',
              expanded: _showActiveDiagnoses,
              onTap: () {
                setState(() => _showActiveDiagnoses = !_showActiveDiagnoses);
              },
            ),
            if (_showActiveDiagnoses)
              if (active.isEmpty)
                _DiagnosisEmptyState(text: l10n.noData)
              else
                ...active.map(_buildDiagnosisCard),
            const SizedBox(height: 10),
            _DiagnosisSectionHeader(
              title: 'Završeno (${finished.length})',
              expanded: _showFinishedDiagnoses,
              onTap: () {
                setState(
                  () => _showFinishedDiagnoses = !_showFinishedDiagnoses,
                );
              },
            ),
            if (_showFinishedDiagnoses)
              if (finished.isEmpty)
                _DiagnosisEmptyState(text: l10n.noData)
              else
                ...finished.map(_buildDiagnosisCard),
          ],
        ],
      ),
    );
  }

  Widget _buildDiagnosisCard(DiagnosisModel diagnosis) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDDE8F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B2138),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                diagnosis.isActive
                    ? Icons.favorite_outline
                    : Icons.history_rounded,
                size: 18,
                color: diagnosis.isActive
                    ? const Color(0xFFE34242)
                    : const Color(0xFF667085),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Medicinska dijagnoza',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 0.2,
                        color: diagnosis.isActive
                            ? const Color(0xFF5B6472)
                            : const Color(0xFF7B8794),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      diagnosis.diagnosisName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 18,
                color: Color(0xFF5B6472),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDiagnosisDate(diagnosis.diagnosedDate),
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF5B6472),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (diagnosis.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              diagnosis.description!,
              style: const TextStyle(fontSize: 13, color: Color(0xFF667085)),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDiagnosisDate(DateTime value) {
    const months = [
      'januar',
      'februar',
      'mart',
      'april',
      'maj',
      'juni',
      'juli',
      'august',
      'septembar',
      'oktobar',
      'novembar',
      'decembar',
    ];

    final month = months[value.month - 1];
    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
    return '${value.day}. $month, $time';
  }

  Widget _buildParameterOverview(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final byKey = {
      for (final reading in _readings) reading.parameterKey: reading,
    };

    final systolic = byKey['blood_pressure_systolic'];
    final diastolic = byKey['blood_pressure_diastolic'];
    final latestUpdate = _readings.isEmpty
        ? null
        : _readings
              .map((e) => e.recordedAt)
              .reduce((a, b) => a.isAfter(b) ? a : b);

    final items = [
      _ParameterItemData(
        parameterKey: 'blood_pressure',
        title: l10n.bloodPressure,
        primaryValue: _buildBloodPressureValue(systolic, diastolic),
        secondaryValue: 'Sys/Dia',
      ),
      _ParameterItemData(
        parameterKey: 'heart_rate',
        title: l10n.heartRate,
        primaryValue: _formatValue(byKey['heart_rate']),
        secondaryValue: 'BPM',
      ),
      _ParameterItemData(
        parameterKey: 'heart_rate_variability',
        title: l10n.heartRateVariability,
        primaryValue: _formatValue(byKey['heart_rate_variability']),
        secondaryValue: 'ms',
      ),
      _ParameterItemData(
        parameterKey: 'oxygen_saturation',
        title: l10n.oxygenSaturation,
        primaryValue: _formatValue(byKey['oxygen_saturation']),
        secondaryValue: '%',
      ),
      _ParameterItemData(
        parameterKey: 'body_temperature',
        title: l10n.bodyTemperature,
        primaryValue: _formatValue(byKey['body_temperature']),
        secondaryValue: '°C',
      ),
      _ParameterItemData(
        parameterKey: 'body_weight',
        title: l10n.weight,
        primaryValue: _formatValue(byKey['body_weight']),
        secondaryValue: 'kg',
      ),
      _ParameterItemData(
        parameterKey: 'body_height',
        title: l10n.height,
        primaryValue: _formatValue(byKey['body_height']),
        secondaryValue: 'cm',
      ),
    ];

    return RefreshIndicator(
      onRefresh: _loadLatestParameters,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 52),
            child: Text(
              l10n.parameterOverview,
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${l10n.lastUpdated}: ${_formatLastUpdated(context, latestUpdate)}',
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF7B8A9B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFF3B82F6)),
              ),
            )
          else if (_errorMessage != null)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE1E8EF)),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Greška pri učitavanju parametara',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(_errorMessage!),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _loadLatestParameters,
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x170D2440),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    _ParameterTile(
                      item: items[i],
                      onTap: () async {
                        final item = items[i];
                        final config = item.parameterKey == 'blood_pressure'
                            ? ParameterDetailConfig.bloodPressure(
                                title: item.title,
                              )
                            : ParameterDetailConfig.single(
                                key: item.parameterKey,
                                title: item.title,
                                unit: item.secondaryValue,
                              );

                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ParameterDetailScreen(config: config),
                          ),
                        );

                        await _loadLatestParameters();
                      },
                    ),
                    if (i != items.length - 1)
                      const Divider(
                        height: 1,
                        indent: 20,
                        endIndent: 20,
                        color: Color(0xFFE8EDF3),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _formatLastUpdated(BuildContext context, DateTime? value) {
    final l10n = AppLocalizations.of(context);
    if (value == null) {
      return l10n.noData;
    }

    final now = DateTime.now();
    final date = DateTime(value.year, value.month, value.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(date).inDays;

    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

    if (diff == 0) {
      return '${l10n.todayAt} $time';
    }

    if (diff == 1) {
      return '${l10n.yesterdayAt} $time';
    }

    return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year} u $time';
  }

  String _buildBloodPressureValue(
    PatientParameterReadingModel? systolic,
    PatientParameterReadingModel? diastolic,
  ) {
    final sys = _formatValue(systolic);
    final dia = _formatValue(diastolic);

    if (sys == '--' && dia == '--') {
      return '--/--';
    }

    return '$sys/$dia';
  }

  String _formatValue(PatientParameterReadingModel? reading) {
    if (reading == null) {
      return '--';
    }

    final value = reading.value;
    if ((value % 1) == 0) {
      return value.toStringAsFixed(0);
    }

    return value.toStringAsFixed(1);
  }
}

class _ParameterItemData {
  final String parameterKey;
  final String title;
  final String primaryValue;
  final String secondaryValue;

  const _ParameterItemData({
    required this.parameterKey,
    required this.title,
    required this.primaryValue,
    required this.secondaryValue,
  });
}

class _ParameterTile extends StatelessWidget {
  final _ParameterItemData item;
  final VoidCallback onTap;

  const _ParameterTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF9AA6B2),
                    ),
                  ),
                  const SizedBox(height: 3),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: item.primaryValue,
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.8,
                          ),
                        ),
                        TextSpan(
                          text: ' ${item.secondaryValue}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF8B96A4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 28,
              color: Color(0xFFA3AFBA),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const _PatientBottomNavBar({
    required this.currentIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF3B82F6);
    const inactiveColor = Color(0xFF22262B);

    final items = <_BottomNavItemData>[
      const _BottomNavItemData(
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        index: 0,
      ),
      const _BottomNavItemData(
        icon: Icons.monitor_heart_outlined,
        activeIcon: Icons.monitor_heart,
        index: 1,
      ),
      const _BottomNavItemData(
        icon: Icons.medical_services_outlined,
        activeIcon: Icons.medical_services,
        index: 2,
      ),
      const _BottomNavItemData(
        icon: Icons.calendar_month_outlined,
        activeIcon: Icons.calendar_month,
        index: 3,
      ),
      const _BottomNavItemData(
        icon: Icons.description_outlined,
        activeIcon: Icons.description,
        index: 4,
      ),
      const _BottomNavItemData(
        icon: Icons.notifications_none,
        activeIcon: Icons.notifications,
        index: 5,
      ),
    ];

    return Container(
      height: 74,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDCE4ED))),
        boxShadow: [
          BoxShadow(
            color: Color(0x100E1E2A),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((item) {
          final isActive = item.index == currentIndex;
          Widget icon = Icon(
            isActive ? item.activeIcon : item.icon,
            color: isActive ? activeColor : inactiveColor,
            size: 24,
          );
          if (item.index == 5) {
            icon = ValueListenableBuilder<int>(
              valueListenable: unreadNotificationCount,
              builder: (context, count, child) => Badge(
                isLabelVisible: count > 0,
                label: Text(count > 99 ? '99+' : '$count'),
                child: child,
              ),
              child: icon,
            );
          }
          return IconButton(onPressed: () => onChanged(item.index), icon: icon);
        }).toList(),
      ),
    );
  }
}

class _BottomNavItemData {
  final IconData icon;
  final IconData activeIcon;
  final int index;

  const _BottomNavItemData({
    required this.icon,
    required this.activeIcon,
    required this.index,
  });
}

class _HomeSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final String actionLabel;
  final VoidCallback onAction;

  const _HomeSectionCard({
    required this.icon,
    required this.title,
    required this.child,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100D2440),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF2F9CFF)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF172033),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentSummary extends StatelessWidget {
  final AppointmentModel appointment;

  const _AppointmentSummary({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final date = appointment.appointmentDate;
    final end = date.add(const Duration(minutes: 30));
    final dateText =
        '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    final timeText =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} - '
        '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$dateText • $timeText',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF172033),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'dr. ${appointment.doctorName ?? '-'}${appointment.location?.isNotEmpty == true ? ' • ${appointment.location}' : ''}',
          style: const TextStyle(color: Color(0xFF667085)),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF5FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFB6DBFF)),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF2F9CFF), size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF1E73D8),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosisSectionHeader extends StatelessWidget {
  final String title;
  final bool expanded;
  final VoidCallback onTap;

  const _DiagnosisSectionHeader({
    required this.title,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
            ),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: const Color(0xFF111827),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosisEmptyState extends StatelessWidget {
  final String text;

  const _DiagnosisEmptyState({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE8F4)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF667085),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PatientTopNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final Future<void> Function() onLogout;

  const _PatientTopNavBar({
    required this.currentIndex,
    required this.onChanged,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    const items = <(String, int)>[
      ('Početna', 0),
      ('Mjerenja', 1),
      ('Terapije', 2),
      ('Termini', 3),
      ('Zdravstveni karton', 4),
      ('Postavke', 6),
    ];

    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.health_and_safety,
            color: Color(0xFF3B82F6),
            size: 32,
          ),
          const SizedBox(width: 8),
          const Text(
            'HEALTHTRACK',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(width: 48),
          for (final item in items) ...[
            InkWell(
              onTap: () => onChanged(item.$2),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  item.$1,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: currentIndex == item.$2
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: currentIndex == item.$2
                        ? const Color(0xFF3B82F6)
                        : const Color(0xFF4B5563),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 32),
          ],
          const Spacer(),
          const LanguageSwitcher(),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Obavijesti',
            icon: const Icon(Icons.notifications_outlined),
            color: const Color(0xFF6B7280),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => Dialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 520,
                    maxHeight: 640,
                  ),
                  child: const PatientNotificationsScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'Profil',
            icon: const Icon(Icons.account_circle_outlined, size: 28),
            iconColor: const Color(0xFF6B7280),
            onSelected: (value) {
              if (value == 'settings') {
                onChanged(6);
              } else {
                onLogout();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, size: 20),
                    SizedBox(width: 8),
                    Text('Postavke'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20, color: Color(0xFFD92D20)),
                    SizedBox(width: 8),
                    Text('Odjava', style: TextStyle(color: Color(0xFFD92D20))),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
