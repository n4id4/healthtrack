import 'package:flutter/material.dart';
import '../../models/therapy_model.dart';

class MedicationDetailsScreen extends StatelessWidget {
  final TherapyModel therapy;
  const MedicationDetailsScreen({super.key, required this.therapy});

  bool _has(String? v) => v != null && v.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Informacije o lijeku')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            therapy.therapyName,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          if (_has(therapy.dosage))
            _InfoCard(
              icon: Icons.medication,
              title: 'Doza',
              text: therapy.dosage!,
            ),
          if (_has(therapy.frequency))
            _InfoCard(
              icon: Icons.schedule,
              title: 'Učestalost',
              text: therapy.frequency!,
            ),
          if (_has(therapy.instructions))
            _InfoCard(
              icon: Icons.assignment,
              title: 'Instrukcije doktora',
              text: therapy.instructions!,
            ),
          _InfoCard(
            icon: Icons.info_outline,
            title: 'Opis lijeka',
            text: _has(therapy.medicationInfo)
                ? therapy.medicationInfo!
                : 'Opis nije unesen.',
          ),
          _InfoCard(
            icon: Icons.warning_amber_rounded,
            title: 'Nuspojave',
            text: _has(therapy.sideEffects)
                ? therapy.sideEffects!
                : 'Nuspojave nisu unesene.',
            accent: const Color(0xFFD97706),
          ),
          const SizedBox(height: 8),
          const Text(
            'Ako primijetite neželjene reakcije, obratite se svom doktoru.',
            style: TextStyle(fontSize: 12, color: Color(0xFF677381)),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final Color accent;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
    this.accent = const Color(0xFF3B82F6),
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(text, style: const TextStyle(height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
