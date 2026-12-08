import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/appointment_model.dart';
import '../../models/patient_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/appointment_service.dart';
import '../../services/patient_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/doctor_bottom_navbar.dart';
import '../../widgets/doctor_navbar.dart';

class DoctorAppointmentsScreen extends StatefulWidget {
  const DoctorAppointmentsScreen({super.key});

  @override
  State<DoctorAppointmentsScreen> createState() =>
      _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState extends State<DoctorAppointmentsScreen> {
  DateTime _weekStart = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  DateTime _mobileMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  List<AppointmentModel> _appointments = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _showFreeTerms = false;
  bool _isLoadingFreeSlots = false;
  String? _freeSlotsError;
  List<DateTime> _freeSlots = const [];
  List<PatientModel> _doctorPatients = const [];
  String? _selectedPatientId;
  DateTime _selectedFreeDate = DateTime.now();
  bool _isBookingFreeSlot = false;
  bool _isMobileMode = false;
  bool _hasInitialized = false;
  final PatientService _patientService = PatientService();
  final AppointmentService _appointmentService = AppointmentService();
  OverlayEntry? _detailsOverlay;

  static const List<String> _bosnianMonths = [
    'Januar',
    'Februar',
    'Mart',
    'April',
    'Maj',
    'Juni',
    'Juli',
    'August',
    'Septembar',
    'Oktobar',
    'Novembar',
    'Decembar',
  ];

  static const List<String> _shortDayNames = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
  ];

  static const int _startHour = 8;
  static const int _endHour = 18;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    _selectedDay = now;
    _mobileMonth = DateTime(now.year, now.month, 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isMobile = MediaQuery.of(context).size.width < 900;

    if (!_hasInitialized) {
      _hasInitialized = true;
      _isMobileMode = isMobile;
      _loadAppointments();
      return;
    }

    if (_isMobileMode != isMobile) {
      _isMobileMode = isMobile;
      _loadAppointments();
    }
  }

  @override
  void dispose() {
    _hideInlineDetails();
    super.dispose();
  }

  Future<void> _loadAppointments() async {
    if (!_isMobileMode) {
      _hideInlineDetails();
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final from = _isMobileMode
          ? DateTime(_mobileMonth.year, _mobileMonth.month, 1)
          : _weekStart;
      final to = _isMobileMode
          ? DateTime(_mobileMonth.year, _mobileMonth.month + 1, 1)
          : _weekStart.add(
              const Duration(days: 5, hours: 23, minutes: 59, seconds: 59),
            );
      final result = await _appointmentService.getDoctorAppointments(from, to);
      if (mounted) {
        setState(() => _appointments = result);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorMessage = e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _previousWeek() {
    setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7)));
    _loadAppointments();
  }

  void _nextWeek() {
    setState(() => _weekStart = _weekStart.add(const Duration(days: 7)));
    _loadAppointments();
  }

  List<AppointmentModel> _appointmentsForSlot(DateTime day, int hour) {
    return _appointments.where((a) {
      final d = a.appointmentDate;
      return d.year == day.year &&
          d.month == day.month &&
          d.day == day.day &&
          d.hour == hour;
    }).toList();
  }

  String get _weekLabel {
    final end = _weekStart.add(const Duration(days: 5));
    final startMonth = _bosnianMonths[_weekStart.month - 1];
    final endMonth = _bosnianMonths[end.month - 1];
    if (_weekStart.month == end.month) {
      return '$startMonth ${_weekStart.day}–${end.day}';
    }
    return '$startMonth ${_weekStart.day} – $endMonth ${end.day}';
  }

  String get _monthLabel => _bosnianMonths[_weekStart.month - 1];

  @override
  Widget build(BuildContext context) {
    final isMobileLayout = MediaQuery.of(context).size.width < 900;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const DoctorNavBar(currentPage: 'appointments'),
      bottomNavigationBar: isMobileLayout
          ? const DoctorBottomNavBar(currentPage: 'appointments')
          : null,
      body: isMobileLayout
          ? _buildMobileAppointmentsView()
          : Column(
              children: [
                _buildTopControls(),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _errorMessage != null
                      ? _buildError()
                      : _buildCalendar(),
                ),
              ],
            ),
    );
  }

  Widget _buildTopControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _DropdownButton(
            label: _monthLabel,
            onPrevious: () {
              final prev = DateTime(_weekStart.year, _weekStart.month - 1, 1);
              setState(() {
                _weekStart = DateTime(
                  prev.year,
                  prev.month,
                  prev.day,
                ).subtract(Duration(days: prev.weekday - 1));
              });
              _loadAppointments();
            },
            onNext: () {
              final next = DateTime(_weekStart.year, _weekStart.month + 1, 1);
              setState(() {
                _weekStart = DateTime(
                  next.year,
                  next.month,
                  next.day,
                ).subtract(Duration(days: next.weekday - 1));
              });
              _loadAppointments();
            },
          ),
          const SizedBox(width: 16),
          _DropdownButton(
            label: 'Sedmica',
            sublabel: _weekLabel,
            onPrevious: _previousWeek,
            onNext: _nextWeek,
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 12),
          Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadAppointments,
            child: const Text('Pokušaj ponovo'),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar() {
    final days = List.generate(6, (i) => _weekStart.add(Duration(days: i)));
    final hours = List.generate(_endHour - _startHour, (i) => _startHour + i);

    const double timeColWidth = 70;
    const double rowHeight = 72;
    const double headerHeight = 56;

    return LayoutBuilder(
      builder: (context, constraints) {
        final dayColWidth = (constraints.maxWidth - timeColWidth) / days.length;

        return SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              children: [
                // Header row with day names
                Row(
                  children: [
                    Container(
                      width: timeColWidth,
                      height: headerHeight,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        border: Border(
                          right: BorderSide(color: Colors.white24),
                          bottom: BorderSide(color: Colors.white24),
                        ),
                      ),
                    ),
                    ...days.map(
                      (day) => _DayHeader(
                        day: day,
                        width: dayColWidth,
                        height: headerHeight,
                      ),
                    ),
                  ],
                ),
                // Grid rows
                ...hours.map((hour) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Time label
                      Container(
                        width: timeColWidth,
                        height: rowHeight,
                        alignment: Alignment.center,
                        padding: EdgeInsets.zero,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          border: Border(
                            right: BorderSide(color: Colors.white24),
                            bottom: BorderSide(color: Colors.white24),
                          ),
                        ),
                        child: Text(
                          '${hour.toString().padLeft(2, '0')}:00',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      // Day cells
                      ...days.map((day) {
                        final appts = _appointmentsForSlot(day, hour);
                        return _TimeSlotCell(
                          appointments: appts,
                          width: dayColWidth,
                          height: rowHeight,
                          onDelete: (id) => _deleteAppointment(id),
                          onDetails: (appt, anchorContext) =>
                              _showInlineDetails(appt, anchorContext),
                        );
                      }),
                    ],
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileAppointmentsView() {
    final selectedAppointments =
        _appointments
            .where((a) => _isSameDay(a.appointmentDate, _selectedDay))
            .toList()
          ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await _loadAppointments();
              if (_showFreeTerms) {
                await _loadFreeSlots();
              }
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              children: [
                const Text(
                  'Kalendar',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() => _showFreeTerms = false);
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: !_showFreeTerms
                              ? const Color(0xFFEAF5FF)
                              : Colors.white,
                          minimumSize: const Size.fromHeight(34),
                          side: const BorderSide(color: Color(0xFFB6DBFF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Moji termini'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() => _showFreeTerms = true);
                          _loadDoctorPatients();
                          _loadFreeSlots();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _showFreeTerms
                              ? const Color(0xFFEAF5FF)
                              : Colors.white,
                          minimumSize: const Size.fromHeight(34),
                          side: const BorderSide(color: Color(0xFFB6DBFF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Slobodni termini'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_showFreeTerms)
                  _buildMobileFreeTerms()
                else
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDDE8F4)),
                    ),
                    child: CalendarDatePicker(
                      initialDate: _selectedDay,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                      currentDate: DateTime.now(),
                      onDisplayedMonthChanged: (month) {
                        final normalized = DateTime(month.year, month.month, 1);
                        if (normalized == _mobileMonth) {
                          return;
                        }
                        setState(() {
                          _mobileMonth = normalized;
                        });
                        _loadAppointments();
                      },
                      onDateChanged: (value) {
                        setState(() {
                          _selectedDay = value;
                        });
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_errorMessage != null)
                  _buildError()
                else if (selectedAppointments.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDDE8F4)),
                    ),
                    child: const Text(
                      'Nema zakazanih termina za odabrani dan.',
                    ),
                  )
                else
                  ...selectedAppointments.map(
                    (appointment) => _DoctorMobileAppointmentCard(
                      appointment: appointment,
                      onCancel: () => _deleteAppointment(appointment.id),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileFreeTerms() {
    final selectedPatientExists = _doctorPatients.any(
      (patient) => patient.id == _selectedPatientId,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: selectedPatientExists ? _selectedPatientId : null,
          hint: const Text('Odaberite pacijenta'),
          decoration: const InputDecoration(
            labelText: 'Odaberite pacijenta',
            border: OutlineInputBorder(),
          ),
          items: _doctorPatients
              .map(
                (patient) => DropdownMenuItem<String>(
                  value: patient.id,
                  child: Text(patient.fullName),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() => _selectedPatientId = value);
          },
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _selectedFreeDate,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 120)),
            );
            if (picked == null) return;
            setState(() => _selectedFreeDate = picked);
            _loadFreeSlots();
          },
          icon: const Icon(Icons.calendar_month),
          label: Text(
            'Datum: ${_selectedFreeDate.day.toString().padLeft(2, '0')}.'
            '${_selectedFreeDate.month.toString().padLeft(2, '0')}.${_selectedFreeDate.year}',
          ),
        ),
        const SizedBox(height: 10),
        if (_isLoadingFreeSlots)
          const Center(child: CircularProgressIndicator())
        else if (_freeSlotsError != null)
          Text(_freeSlotsError!, style: const TextStyle(color: Colors.red))
        else if (_freeSlots.isEmpty)
          const Text('Nema slobodnih termina za odabrani datum.')
        else
          ..._freeSlots.map(_buildMobileFreeSlotCard),
      ],
    );
  }

  Widget _buildMobileFreeSlotCard(DateTime slot) {
    final end = slot.add(const Duration(minutes: 30));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDDE8F4)),
      ),
      child: ListTile(
        title: Text(
          '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')} - '
          '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text('Bijeli brijeg'),
        trailing: ElevatedButton(
          onPressed: _selectedPatientId == null || _isBookingFreeSlot
              ? null
              : () => _bookFreeSlot(slot),
          child: Text(_isBookingFreeSlot ? 'ZAKAZIVANJE...' : 'ZAKAŽI TERMIN'),
        ),
      ),
    );
  }

  Future<void> _loadDoctorPatients() async {
    try {
      final patients = await _patientService.getPatients();
      if (!mounted) return;
      setState(() {
        _doctorPatients = patients;
        final currentId = _selectedPatientId;
        final hasCurrent =
            currentId != null &&
            patients.any((patient) => patient.id == currentId);
        _selectedPatientId = hasCurrent
            ? currentId
            : (patients.isNotEmpty ? patients.first.id : null);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _freeSlotsError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadFreeSlots() async {
    setState(() {
      _isLoadingFreeSlots = true;
      _freeSlotsError = null;
    });
    try {
      final slots = await _appointmentService.getMyFreeSlotsAsDoctor(
        _selectedFreeDate,
      );
      if (!mounted) return;
      setState(() {
        _freeSlots = slots;
        _isLoadingFreeSlots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _freeSlotsError = e.toString().replaceFirst('Exception: ', '');
        _isLoadingFreeSlots = false;
      });
    }
  }

  Future<void> _bookFreeSlot(DateTime slot) async {
    final patientId = _selectedPatientId;
    if (patientId == null || _isBookingFreeSlot) return;
    setState(() => _isBookingFreeSlot = true);
    try {
      await _appointmentService.bookAppointment(
        patientId: patientId,
        appointmentDate: slot,
        appointmentType: 'Kontrola',
        location: 'Bijeli brijeg',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Termin je uspješno zakazan.')),
      );
      await _loadAppointments();
      await _loadFreeSlots();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isBookingFreeSlot = false);
    }
  }

  Future<void> _deleteAppointment(int id) async {
    _hideInlineDetails();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Otkaži termin'),
        content: const Text(
          'Da li ste sigurni da želite otkazati ovaj termin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ne'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Da, otkaži'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _appointmentService.cancelDoctorAppointment(id);
        if (!mounted) {
          return;
        }

        setState(() {
          _appointments.removeWhere((a) => a.id == id);
        });
      } catch (e) {
        if (!mounted) {
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _hideInlineDetails() {
    _detailsOverlay?.remove();
    _detailsOverlay = null;
  }

  void _showInlineDetails(AppointmentModel appt, BuildContext anchorContext) {
    _hideInlineDetails();

    final overlayState = Overlay.of(context);

    final anchorRenderBox = anchorContext.findRenderObject() as RenderBox?;
    if (anchorRenderBox == null) {
      _showDetails(appt);
      return;
    }

    final anchorPosition = anchorRenderBox.localToGlobal(Offset.zero);
    final anchorSize = anchorRenderBox.size;
    final screenSize = MediaQuery.of(context).size;

    const panelWidth = 310.0;
    const panelHeight = 290.0;
    const gap = 8.0;
    const edgePadding = 8.0;

    final canOpenRight =
        anchorPosition.dx + anchorSize.width + gap + panelWidth <=
        screenSize.width - edgePadding;

    final left = canOpenRight
        ? anchorPosition.dx + anchorSize.width + gap
        : (anchorPosition.dx - panelWidth - gap).clamp(
            edgePadding,
            screenSize.width - panelWidth - edgePadding,
          );

    final top = anchorPosition.dy.clamp(
      edgePadding,
      screenSize.height - panelHeight - edgePadding,
    );

    _detailsOverlay = OverlayEntry(
      builder: (overlayContext) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _hideInlineDetails,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: panelWidth,
            child: _AppointmentInlineDetailsCard(
              appointment: appt,
              onClose: _hideInlineDetails,
              onExpand: () {
                _hideInlineDetails();
                _showDetails(appt);
              },
            ),
          ),
        ],
      ),
    );

    overlayState.insert(_detailsOverlay!);
  }

  void _showDetails(AppointmentModel appt) {
    showDialog(
      context: context,
      barrierColor: Colors.black12,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: _AppointmentDetailsPopup(appointment: appt),
          ),
        ),
      ),
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _DoctorMobileAppointmentCard extends StatelessWidget {
  final AppointmentModel appointment;
  final VoidCallback onCancel;

  const _DoctorMobileAppointmentCard({
    required this.appointment,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final start = appointment.appointmentDate;
    final end = start.add(const Duration(hours: 1));
    final weekday = _weekdayAbbrev(start.weekday);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD5E4F5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x180A223B),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF2F9CFF),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                bottomLeft: Radius.circular(14),
              ),
            ),
            child: Column(
              children: [
                Text(
                  weekday,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  start.day.toString().padLeft(2, '0'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')} - '
                          '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: onCancel,
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close,
                            size: 18,
                            color: Color(0xFF8E99A5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${appointment.appointmentType} sa pacijentom ${appointment.patientName ?? 'Nepoznato'}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF4B5563),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if ((appointment.location ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      appointment.location!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _weekdayAbbrev(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'PON';
      case DateTime.tuesday:
        return 'UTO';
      case DateTime.wednesday:
        return 'SRI';
      case DateTime.thursday:
        return 'CET';
      case DateTime.friday:
        return 'PET';
      case DateTime.saturday:
        return 'SUB';
      default:
        return 'NED';
    }
  }
}

class _DropdownButton extends StatefulWidget {
  final String label;
  final String? sublabel;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _DropdownButton({
    required this.label,
    this.sublabel,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  State<_DropdownButton> createState() => _DropdownButtonState();
}

class _DropdownButtonState extends State<_DropdownButton> {
  final GlobalKey _key = GlobalKey();

  void _openMenu() {
    final renderBox = _key.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy + size.height + 4,
        offset.dx + size.width,
        0,
      ),
      items: [
        PopupMenuItem(
          value: 'prev',
          child: Row(
            children: const [
              Icon(Icons.chevron_left, size: 18),
              SizedBox(width: 4),
              Text('Prethodna'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'next',
          child: Row(
            children: const [
              Icon(Icons.chevron_right, size: 18),
              SizedBox(width: 4),
              Text('Sljedeća'),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (value == 'prev') widget.onPrevious();
      if (value == 'next') widget.onNext();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: _key,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 16),
          Text(
            widget.sublabel != null ? widget.sublabel! : widget.label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
          const SizedBox(width: 8),
          Container(width: 1, height: 24, color: Colors.white38),
          IconButton(
            icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: _openMenu,
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  final DateTime day;
  final double width;
  final double height;

  const _DayHeader({
    required this.day,
    required this.width,
    required this.height,
  });

  static const List<String> _dayNames = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
  ];

  @override
  Widget build(BuildContext context) {
    final dayName = _dayNames[day.weekday - 1];
    final isToday = _isToday(day);
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday ? AppColors.primaryDark : AppColors.primary,
        border: const Border(
          right: BorderSide(color: Colors.white24),
          bottom: BorderSide(color: Colors.white24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            day.day.toString().padLeft(2, '0'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          Text(
            dayName,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  bool _isToday(DateTime day) {
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }
}

class _TimeSlotCell extends StatelessWidget {
  final List<AppointmentModel> appointments;
  final double width;
  final double height;
  final void Function(int id) onDelete;
  final void Function(AppointmentModel appt, BuildContext anchorContext)
  onDetails;

  const _TimeSlotCell({
    required this.appointments,
    required this.width,
    required this.height,
    required this.onDelete,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      constraints: BoxConstraints(minHeight: height),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          right: BorderSide(color: AppColors.border),
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: appointments.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: appointments
                  .map(
                    (a) => _AppointmentCard(
                      appointment: a,
                      onDelete: () => onDelete(a.id),
                      onDetails: (anchorContext) => onDetails(a, anchorContext),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final AppointmentModel appointment;
  final VoidCallback onDelete;
  final void Function(BuildContext anchorContext) onDetails;

  const _AppointmentCard({
    required this.appointment,
    required this.onDelete,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accentLight,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.primaryLight, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${appointment.patientName ?? 'Pacijent'} - ${appointment.appointmentType}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              InkWell(
                onTap: onDelete,
                child: const Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => onDetails(context),
                child: const Icon(
                  Icons.list_alt_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppointmentInlineDetailsCard extends StatefulWidget {
  final AppointmentModel appointment;
  final VoidCallback onClose;
  final VoidCallback onExpand;

  const _AppointmentInlineDetailsCard({
    required this.appointment,
    required this.onClose,
    required this.onExpand,
  });

  @override
  State<_AppointmentInlineDetailsCard> createState() =>
      _AppointmentInlineDetailsCardState();
}

class _AppointmentInlineDetailsCardState
    extends State<_AppointmentInlineDetailsCard> {
  bool _sendEmail = true;
  final TextEditingController _messageController = TextEditingController();

  static const List<String> _weekdayNames = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
    'Nedjelja',
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    final dateText = _formatDateAndRange(appointment.appointmentDate);

    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.primaryLight),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    appointment.appointmentType,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: widget.onExpand,
                  child: const Icon(
                    Icons.open_in_full,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              dateText,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    appointment.location ?? 'Bolnica Bijeli Brijeg',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Slanje podsjetnika',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: _sendEmail,
                    visualDensity: VisualDensity.compact,
                    activeColor: AppColors.primary,
                    onChanged: (value) {
                      setState(() {
                        _sendEmail = value ?? false;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Email', style: TextStyle(fontSize: 14)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Poruka:',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 34,
              child: TextField(
                controller: _messageController,
                decoration: const InputDecoration(
                  hintText: 'Type your message...',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                onPressed: () => _sendReminder(widget.onClose),
                child: const Text(
                  'POŠALJI PODSJETNIK',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendReminder(VoidCallback close) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppointmentService().sendAppointmentReminder(
        widget.appointment.id,
        message: _messageController.text,
        sendEmail: _sendEmail,
      );
      close();
      messenger.showSnackBar(
        const SnackBar(content: Text('Podsjetnik je uspješno poslan.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  String _formatDateAndRange(DateTime value) {
    final weekday = _weekdayNames[value.weekday - 1];
    final startHour = value.hour.toString().padLeft(2, '0');
    final startMinute = value.minute.toString().padLeft(2, '0');
    final end = value.add(const Duration(hours: 1));
    final endHour = end.hour.toString().padLeft(2, '0');
    final endMinute = end.minute.toString().padLeft(2, '0');

    return '$weekday, ${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}. '
        '$startHour:$startMinute - $endHour:$endMinute';
  }
}

class _AppointmentDetailsPopup extends StatefulWidget {
  final AppointmentModel appointment;

  const _AppointmentDetailsPopup({required this.appointment});

  @override
  State<_AppointmentDetailsPopup> createState() =>
      _AppointmentDetailsPopupState();
}

class _AppointmentDetailsPopupState extends State<_AppointmentDetailsPopup> {
  bool _sendEmail = true;
  final TextEditingController _messageController = TextEditingController();

  static const List<String> _weekdayNames = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
    'Nedjelja',
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    final dateText = _formatDateAndRange(appointment.appointmentDate);

    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.primaryLight),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    appointment.appointmentType,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(
                    Icons.close,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              dateText,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    appointment.location ?? 'Bolnica Bijeli Brijeg',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Slanje podsjetnika',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: _sendEmail,
                    visualDensity: VisualDensity.compact,
                    activeColor: AppColors.primary,
                    onChanged: (value) {
                      setState(() {
                        _sendEmail = value ?? false;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Email', style: TextStyle(fontSize: 14)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Poruka:',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 34,
              child: TextField(
                controller: _messageController,
                decoration: const InputDecoration(
                  hintText: 'Type your message...',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                onPressed: () =>
                    _sendReminder(() => Navigator.of(context).pop()),
                child: const Text(
                  'POŠALJI PODSJETNIK',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendReminder(VoidCallback close) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppointmentService().sendAppointmentReminder(
        widget.appointment.id,
        message: _messageController.text,
        sendEmail: _sendEmail,
      );
      close();
      messenger.showSnackBar(
        const SnackBar(content: Text('Podsjetnik je uspješno poslan.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  String _formatDateAndRange(DateTime value) {
    final weekday = _weekdayNames[value.weekday - 1];
    final startHour = value.hour.toString().padLeft(2, '0');
    final startMinute = value.minute.toString().padLeft(2, '0');
    final end = value.add(const Duration(hours: 1));
    final endHour = end.hour.toString().padLeft(2, '0');
    final endMinute = end.minute.toString().padLeft(2, '0');

    return '$weekday, ${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}. '
        '$startHour:$startMinute - $endHour:$endMinute';
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
