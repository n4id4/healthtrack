import 'package:flutter/material.dart';

import '../models/medication_model.dart';
import '../services/medication_service.dart';

class MedicationNameField extends StatefulWidget {
  const MedicationNameField({
    super.key,
    required this.controller,
    required this.sideEffectsController,
    this.service,
  });

  final TextEditingController controller;
  final TextEditingController sideEffectsController;
  final MedicationService? service;

  @override
  State<MedicationNameField> createState() => _MedicationNameFieldState();
}

class _MedicationNameFieldState extends State<MedicationNameField> {
  late final _service = widget.service ?? MedicationService();
  List<MedicationModel>? _medications;
  String? _error;

  bool get _bs => Localizations.localeOf(context).languageCode == 'bs';
  String _t(String bs, String en) => _bs ? bs : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _error = null; _medications = null; });
    try {
      final items = await _service.getMedications();
      if (mounted) setState(() => _medications = items);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _choose() async {
    final chosen = await showDialog<MedicationModel>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Odaberi lijek', 'Select medication')),
        content: SizedBox(
          width: 400,
          child: _medications!.isEmpty
              ? Text(_t('Nema lijekova u šifarniku.', 'The catalog is empty.'))
              : ListView(
                  shrinkWrap: true,
                  children: _medications!.map((item) => ListTile(
                    title: Text(item.name),
                    onTap: () => Navigator.pop(context, item),
                  )).toList(),
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(_t('Odustani', 'Cancel')))],
      ),
    );
    if (chosen != null) {
      widget.controller.text = chosen.name;
      widget.sideEffectsController.text = chosen.sideEffects ?? '';
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: widget.controller,
        decoration: InputDecoration(
          labelText: _t('Naziv lijeka', 'Medication name'),
          helperText: _t('Odaberi lijek ili unesi novi naziv', 'Select a medication or enter a new name'),
        ),
      ),
      if (_error != null)
        Row(children: [
          Expanded(child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          TextButton(onPressed: _load, child: Text(_t('Ponovi', 'Retry'))),
        ])
      else if (_medications == null)
        const LinearProgressIndicator()
      else
        TextButton.icon(
          onPressed: _choose,
          icon: const Icon(Icons.list),
          label: Text(_t('Odaberi iz šifarnika', 'Select from catalog')),
        ),
    ],
  );
}
