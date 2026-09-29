import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/appointment_model.dart';
import '../../models/doctor_option_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/patient_service.dart';

class PatientAppointmentsScreen extends StatefulWidget {
  const PatientAppointmentsScreen({super.key});

  @override
  State<PatientAppointmentsScreen> createState() =>
      _PatientAppointmentsScreenState();
}

class _PatientAppointmentsScreenState extends State<PatientAppointmentsScreen> {
  final PatientService _patientService = PatientService();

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
      final userId =
          Provider.of<AuthProvider>(context, listen: false).currentUser?.userId;
      if (userId == null || userId.isEmpty) {
        throw Exception('Pacijent nije prijavljen.');
      }

      final appointments = await _patientService.getAppointments(userId);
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
      final doctors = await _patientService.getDoctorsForAppointments();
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
      final slots = await _patientService.getFreeSlotsForDoctor(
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

  Future<void> _bookSlot(DateTime slot) async {
    final doctorId = _selectedDoctorId;
    if (doctorId == null || doctorId.isEmpty || _isBookingSlot) {
      return;
    }

    setState(() {
      _isBookingSlot = true;
    });

    try {
      await _patientService.bookAppointment(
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
              value: _selectedDoctorId,
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF2F9CFF),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
            else if (_myAppointments.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDDE8F4)),
                ),
                child: const Text('Nemate zakazanih termina.'),
              )
            else
              ..._myAppointments.map((appointment) {
                final start = appointment.appointmentDate;
                final end = start.add(const Duration(hours: 1));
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
                      '${start.day.toString().padLeft(2, '0')}.${start.month.toString().padLeft(2, '0')}.${start.year} • '
                      '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')} - '
                      '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${appointment.appointmentType} • dr. ${appointment.doctorName ?? '-'}',
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}
