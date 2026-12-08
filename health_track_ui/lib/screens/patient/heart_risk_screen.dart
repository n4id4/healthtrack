import 'package:flutter/material.dart';

import '../../models/heart_risk_assessment_model.dart';
import '../../services/heart_risk_service.dart';

class HeartRiskScreen extends StatefulWidget {
  const HeartRiskScreen({super.key});

  @override
  State<HeartRiskScreen> createState() => _HeartRiskScreenState();
}

class _HeartRiskScreenState extends State<HeartRiskScreen> {
  final _service = HeartRiskService();
  bool? _hasDisease;
  bool _loading = false;
  bool _emailEnabled = false;
  String? _error;
  HeartRiskAssessmentModel? _result;

  @override
  void initState() {
    super.initState();
    _loadEmailPreference();
  }

  Future<void> _loadEmailPreference() async {
    try {
      final enabled = await _service.getHeartRiskEmailEnabled();
      if (mounted) setState(() => _emailEnabled = enabled);
    } catch (_) {
      // The toggle simply stays off if the preference cannot be loaded.
    }
  }

  Future<void> _toggleEmail(bool value) async {
    setState(() => _emailEnabled = value);
    try {
      await _service.setHeartRiskEmailEnabled(value);
    } catch (_) {
      if (mounted) setState(() => _emailEnabled = !value);
    }
  }

  Future<void> _assess() async {
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _service.assessHeartRisk(
        hasKnownCoronaryDisease: false,
      );
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '-';
    return '${d.day.toString().padLeft(2, '0')}.'
        '${d.month.toString().padLeft(2, '0')}.${d.year}.';
  }

  String _bandLabel(String band) {
    switch (band) {
      case 'High':
        return 'viša procijenjena vjerovatnoća';
      case 'Moderate':
        return 'umjerena procijenjena vjerovatnoća';
      default:
        return 'niža procijenjena vjerovatnoća';
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Procjena rizika od bolesti srca')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Istraživački prototip. Procjena koristi vašu dob, spol, krvni '
            'pritisak, težinu i visinu. Nije dijagnoza.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Da li vam je ikada dijagnosticirana koronarna bolest srca?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          RadioListTile<bool>(
            title: const Text('Ne'),
            value: false,
            groupValue: _hasDisease,
            onChanged: (v) => setState(() => _hasDisease = v),
          ),
          RadioListTile<bool>(
            title: const Text('Da'),
            value: true,
            groupValue: _hasDisease,
            onChanged: (v) => setState(() => _hasDisease = v),
          ),
          if (_hasDisease == true)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Ova procjena nije namijenjena osobama s postojećom koronarnom '
                'bolešću. Obratite se svom ljekaru.',
              ),
            ),
          ElevatedButton(
            onPressed: (_hasDisease == false && !_loading) ? _assess : null,
            child: _loading
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Izračunaj procjenu'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          if (result != null) ...[
            const SizedBox(height: 20),
            Text(
              '${(result.probability * 100).toStringAsFixed(1)}%',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
            ),
            Text(
              'Procjena rizika u narednih 10 godina - '
              '${_bandLabel(result.band)}',
            ),
            const SizedBox(height: 12),
            Text(
              'Krvni pritisak izmjeren: ${_formatDate(result.bloodPressureRecordedAt)}',
            ),
            Text('Težina izmjerena: ${_formatDate(result.weightRecordedAt)}'),
            Text('Visina izmjerena: ${_formatDate(result.heightRecordedAt)}'),
            const SizedBox(height: 8),
            const Text('Stariji podaci mogu dati manje pouzdanu procjenu.'),
            const SizedBox(height: 8),
            Text(
              result.notice,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
            if (result.recommendationCreated)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Preporuka je dodana u vaše obavijesti.'),
              ),
          ],
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Šalji preporuke o srcu i na email'),
            value: _emailEnabled,
            onChanged: _toggleEmail,
          ),
        ],
      ),
    );
  }
}