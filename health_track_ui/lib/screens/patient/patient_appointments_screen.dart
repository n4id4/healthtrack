import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/appointment_model.dart';
import '../../models/doctor_option_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/appointment_service.dart';

class PatientAppointmentsScreen extends StatefulWidget {
  const PatientAppointmentsScreen({super.key});

  @override
  State<PatientAppointmentsScreen> createState() =>
      _PatientAppointmentsScreenState();
}

class _PatientAppointmentsScreenState extends State<PatientAppointmentsScreen> {
  final AppointmentService _appointmentService = AppointmentService();

  bool _showFreeTerms = false;
  bool _isLoadingMyAppointments = true;
  bool _isLoadingFreeSlots = false;
  bool _isBookingSlot = false;
  String? _errorMessage;

  List<AppointmentModel> _myAppointments = const [];
  List<DoctorOptionModel> _doctors = const [];
  String? _selectedDoctorId;
  DateTime _selectedDate = DateTime.now();
  List<DateTime> _freeSlots = const [];
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDay;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  List<AppointmentModel> get _visibleAppointments {
    final list = _selectedDay == null
        ? [..._myAppointments]
        : _myAppointments
              .where((a) => _dayOnly(a.appointmentDate) == _selectedDay)
              .toList();
    list.sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));
    return list;
  }

  @override
  void initState() {
    super.initState();
    _loadMyAppointments();
    _loadDoctors();
  }

  Future<void> _loadMyAppointments() async {
    setState(() {
      _isLoadingMyAppointments = true;
      _errorMessage = null;
    });

    try {
      final userId = Provider.of<AuthProvider>(
        context,
        listen: false,
      ).currentUser?.userId;
      if (userId == null || userId.isEmpty) {
        throw Exception('Pacijent nije prijavljen.');
      }

      final appointments = await _appointmentService.getAppointments(userId);
      if (!mounted) {
        return;
      }

      setState(() {
        _myAppointments = appointments;
        _isLoadingMyAppointments = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoadingMyAppointments = false;
      });
    }
  }

  Future<void> _loadDoctors() async {
    try {
      final doctors = await _appointmentService.getDoctorsForAppointments();
      if (!mounted) {
        return;
      }

      setState(() {
        _doctors = doctors;
        _selectedDoctorId = doctors.isNotEmpty ? doctors.first.doctorId : null;
      });

      if (_selectedDoctorId != null) {
        await _loadFreeSlots();
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _loadFreeSlots() async {
    final doctorId = _selectedDoctorId;
    if (doctorId == null || doctorId.isEmpty) {
      setState(() {
        _freeSlots = const [];
      });
      return;
    }

    setState(() {
      _isLoadingFreeSlots = true;
      _errorMessage = null;
    });

    try {
      final slots = await _appointmentService.getFreeSlotsForDoctor(
        doctorId,
        _selectedDate,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _freeSlots = slots;
        _isLoadingFreeSlots = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoadingFreeSlots = false;
      });
    }
  }

  Future<void> _cancelAppointment(AppointmentModel appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Otkazivanje termina'),
        content: const Text(
          'Da li ste sigurni da želite otkazati ovaj termin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ne'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Da, otkaži'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _appointmentService.cancelMyAppointment(appointment.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Termin je otkazan.')));
      await _loadMyAppointments();
      if (_showFreeTerms) await _loadFreeSlots();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<void> _bookSlot(DateTime slot) async {
    final doctorId = _selectedDoctorId;
    if (doctorId == null || doctorId.isEmpty || _isBookingSlot) {
      return;
    }

    setState(() {
      _isBookingSlot = true;
    });

    try {
      await _appointmentService.bookAppointment(
        doctorId: doctorId,
        appointmentDate: slot,
        appointmentType: 'Kontrola',
        location: 'Bijeli brijeg',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Termin je uspješno zakazan.')),
      );

      await _loadMyAppointments();
      await _loadFreeSlots();
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isBookingSlot = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        await _loadMyAppointments();
        await _loadFreeSlots();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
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
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _showFreeTerms = false;
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: !_showFreeTerms
                          ? const Color(0xFFEAF5FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFB6DBFF)),
                    ),
                    child: const Text(
                      'Moji termini',
                      style: TextStyle(
                        color: Color(0xFF2E7FEA),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _showFreeTerms = true;
                    });
                    _loadFreeSlots();
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _showFreeTerms
                          ? const Color(0xFFEAF5FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFB6DBFF)),
                    ),
                    child: const Text(
                      'Slobodni termini',
                      style: TextStyle(
                        color: Color(0xFF2E7FEA),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          if (_showFreeTerms) ...[
            DropdownButtonFormField<String>(
              initialValue: _selectedDoctorId,
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF2F9CFF),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              dropdownColor: Colors.white,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              iconEnabledColor: Colors.white,
              items: _doctors
                  .map(
                    (doctor) => DropdownMenuItem<String>(
                      value: doctor.doctorId,
                      child: Text(
                        doctor.specialization?.trim().isNotEmpty == true
                            ? 'dr. ${doctor.fullName} (${doctor.specialization})'
                            : 'dr. ${doctor.fullName}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black87),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedDoctorId = value;
                });
                _loadFreeSlots();
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime.now().add(const Duration(days: 120)),
                );

                if (picked == null) {
                  return;
                }

                setState(() {
                  _selectedDate = picked;
                });
                _loadFreeSlots();
              },
              icon: const Icon(Icons.calendar_month),
              label: Text(
                'Datum: ${_selectedDate.day.toString().padLeft(2, '0')}.${_selectedDate.month.toString().padLeft(2, '0')}.${_selectedDate.year}',
              ),
            ),
            const SizedBox(height: 8),
            if (_isLoadingFreeSlots)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_freeSlots.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDDE8F4)),
                ),
                child: const Text('Nema slobodnih termina za odabrani datum.'),
              )
            else
              ..._freeSlots.map((slot) {
                final end = slot.add(const Duration(minutes: 30));
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDDE8F4)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x150B2138),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListTile(
                    title: Text(
                      '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')} - '
                      '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('Bijeli brijeg'),
                    trailing: ElevatedButton(
                      onPressed: _isBookingSlot ? null : () => _bookSlot(slot),
                      child: Text(
                        _isBookingSlot ? 'ZAKAZIVANJE...' : 'ZAKAŽI TERMIN',
                      ),
                    ),
                  ),
                );
              }),
          ] else ...[
            if (_isLoadingMyAppointments)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _AppointmentCalendar(
                month: _visibleMonth,
                selectedDay: _selectedDay,
                appointmentDays: _myAppointments
                    .map((a) => _dayOnly(a.appointmentDate))
                    .toSet(),
                onMonthChanged: (m) => setState(() => _visibleMonth = m),
                onDaySelected: (d) => setState(() {
                  _selectedDay = _selectedDay == d ? null : d;
                }),
              ),
              const SizedBox(height: 14),
              if (_visibleAppointments.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDDE8F4)),
                  ),
                  child: Text(
                    _selectedDay == null
                        ? 'Nemate zakazanih termina.'
                        : 'Nemate termina za odabrani dan.',
                  ),
                )
              else
                ..._visibleAppointments.map(
                  (appointment) => _AppointmentCard(
                    appointment: appointment,
                    onCancel: () => _cancelAppointment(appointment),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

const _calendarBlue = Color(0xFF2F9CFF);
const _weekdayLabels = ['Po', 'Ut', 'Sr', 'Če', 'Pe', 'Su', 'Ne'];
const _weekdayNames = ['PON', 'UTO', 'SRI', 'ČET', 'PET', 'SUB', 'NED'];
const _monthNames = [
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

String _two(int v) => v.toString().padLeft(2, '0');

class _AppointmentCalendar extends StatelessWidget {
  const _AppointmentCalendar({
    required this.month,
    required this.selectedDay,
    required this.appointmentDays,
    required this.onMonthChanged,
    required this.onDaySelected,
  });

  final DateTime month;
  final DateTime? selectedDay;
  final Set<DateTime> appointmentDays;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leading = DateTime(month.year, month.month).weekday - 1;
    final rows = ((leading + daysInMonth) / 7).ceil();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: _calendarBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month - 1)),
                icon: const Icon(Icons.arrow_left, color: Colors.white),
              ),
              Expanded(
                child: Text(
                  '${_monthNames[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month + 1)),
                icon: const Icon(Icons.arrow_right, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: _weekdayLabels
                .map(
                  (l) => Expanded(
                    child: Text(
                      l,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          for (var r = 0; r < rows; r++)
            Row(
              children: List.generate(7, (c) {
                final day = r * 7 + c - leading + 1;
                if (day < 1 || day > daysInMonth) {
                  return const Expanded(child: SizedBox(height: 40));
                }
                final date = DateTime(month.year, month.month, day);
                final isSelected = selectedDay == date;
                final isToday = date == todayOnly;
                final hasAppointment = appointmentDays.contains(date);
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onDaySelected(date),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : null,
                          borderRadius: BorderRadius.circular(6),
                          border: isToday && !isSelected
                              ? Border.all(color: Colors.white, width: 1.5)
                              : null,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: hasAppointment
                                    ? FontWeight.w900
                                    : FontWeight.w500,
                                color: isSelected
                                    ? _calendarBlue
                                    : Colors.white,
                              ),
                            ),
                            if (hasAppointment)
                              Positioned(
                                bottom: 3,
                                child: Container(
                                  width: 4,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected
                                        ? _calendarBlue
                                        : Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.appointment, required this.onCancel});

  final AppointmentModel appointment;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final start = appointment.appointmentDate;
    final end = start.add(const Duration(hours: 1));
    final location = appointment.location?.trim().isNotEmpty == true
        ? appointment.location!.trim()
        : 'Bijeli brijeg';
    final cancelled =
        appointment.status.toLowerCase().startsWith('otkaz') ||
        appointment.status.toLowerCase() == 'cancelled';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2A0B2138),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 70,
              decoration: BoxDecoration(
                color: cancelled ? const Color(0xFF9AA7B5) : _calendarBlue,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _weekdayNames[start.weekday - 1],
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _two(start.day),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text(
                  '${_two(start.hour)}:${_two(start.minute)}\n-\n${_two(end.hour)}:${_two(end.minute)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: cancelled
                          ? const SizedBox(height: 20)
                          : InkWell(
                              onTap: onCancel,
                              child: const Icon(
                                Icons.close,
                                size: 20,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                    ),
                    Text(
                      '${appointment.appointmentType} kod dr. '
                      '${appointment.doctorName ?? '-'} na lokaciji $location'
                      '${cancelled ? ' (otkazan)' : ''}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF3B3B3B),
                        height: 1.3,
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
}
