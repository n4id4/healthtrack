import 'package:flutter/material.dart';

import '../../models/medication_model.dart';
import '../../services/medication_service.dart';

class AdminMedicationsScreen extends StatefulWidget {
  const AdminMedicationsScreen({super.key, this.service});
  final MedicationService? service;

  @override
  State<AdminMedicationsScreen> createState() => _AdminMedicationsScreenState();
}

class _AdminMedicationsScreenState extends State<AdminMedicationsScreen> {
  late final _service = widget.service ?? MedicationService();
  final _search = TextEditingController();
  List<MedicationModel> _items = [];
  bool _loading = true;
  String? _error;
  bool get _bs => Localizations.localeOf(context).languageCode == 'bs';
  String _t(String bs, String en) => _bs ? bs : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final items = await _service.getMedications(search: _search.text.trim());
      if (mounted) setState(() { _items = items; _loading = false; });
    } catch (error) {
      if (mounted) setState(() { _error = error.toString().replaceFirst('Exception: ', ''); _loading = false; });
    }
  }

  Future<void> _edit([MedicationModel? medication]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MedicationForm(service: _service, medication: medication, bs: _bs),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(MedicationModel medication) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Brisanje lijeka', 'Delete medication')),
        content: Text(_t('Obrisati lijek ${medication.name}?', 'Delete ${medication.name}?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_t('Odustani', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_t('Obriši', 'Delete'))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteMedication(medication.id);
      if (mounted) await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_t('Šifarnik lijekova', 'Medication catalog'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(),
      icon: const Icon(Icons.add),
      label: Text(_t('Dodaj lijek', 'Add medication')),
    ),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Expanded(child: TextField(
            controller: _search,
            decoration: InputDecoration(labelText: _t('Pretraga po nazivu', 'Search by name')),
            onSubmitted: (_) => _load(),
          )),
          IconButton(onPressed: _load, icon: const Icon(Icons.search)),
        ]),
        const SizedBox(height: 12),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!),
                TextButton(onPressed: _load, child: Text(_t('Ponovi', 'Retry'))),
              ]))
            : _items.isEmpty
              ? Center(child: Text(_t('Nema pronađenih lijekova.', 'No medications found.')))
              : ListView.builder(
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Card(child: ListTile(
                      title: Text(item.name),
                      subtitle: item.isUsed ? Text(_t('Koristi se u terapiji', 'Used in therapy')) : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: item.isUsed ? _t('Lijek se koristi u terapiji', 'Medication is used in therapy') : _t('Uredi', 'Edit'),
                          onPressed: item.isUsed ? null : () => _edit(item),
                          icon: const Icon(Icons.edit),
                        ),
                        IconButton(
                          tooltip: item.isUsed ? _t('Lijek se koristi u terapiji', 'Medication is used in therapy') : _t('Obriši', 'Delete'),
                          onPressed: item.isUsed ? null : () => _delete(item),
                          icon: const Icon(Icons.delete),
                        ),
                      ]),
                    ));
                  },
                )),
      ]),
    ),
  );
}

class _MedicationForm extends StatefulWidget {
  const _MedicationForm({required this.service, required this.medication, required this.bs});
  final MedicationService service;
  final MedicationModel? medication;
  final bool bs;
  @override
  State<_MedicationForm> createState() => _MedicationFormState();
}

class _MedicationFormState extends State<_MedicationForm> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.medication?.name);
  late final _description = TextEditingController(text: widget.medication?.description);
  late final _dosage = TextEditingController(text: widget.medication?.dosage);
  late final _sideEffects = TextEditingController(text: widget.medication?.sideEffects);
  bool _saving = false;
  String? _error;
  String _t(String bs, String en) => widget.bs ? bs : en;

  @override
  void dispose() {
    _name.dispose(); _description.dispose(); _dosage.dispose(); _sideEffects.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() { _saving = true; _error = null; });
    final body = {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'dosage': _dosage.text.trim(),
      'sideEffects': _sideEffects.text.trim(),
    };
    try {
      if (widget.medication == null) {
        await widget.service.createMedication(body);
      } else {
        await widget.service.updateMedication(widget.medication!.id, body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() { _saving = false; _error = error.toString().replaceFirst('Exception: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.medication == null ? _t('Dodaj lijek', 'Add medication') : _t('Uredi lijek', 'Edit medication')),
    content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(
      key: _key,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(
          controller: _name,
          maxLength: 200,
          decoration: InputDecoration(labelText: _t('Naziv lijeka', 'Medication name')),
          validator: (value) => value == null || value.trim().isEmpty ? _t('Naziv je obavezan.', 'Name is required.') : null,
        ),
        TextFormField(controller: _description, maxLength: 4000, maxLines: 2, decoration: InputDecoration(labelText: _t('Opis', 'Description'))),
        TextFormField(controller: _dosage, maxLength: 200, decoration: InputDecoration(labelText: _t('Doza', 'Dosage'))),
        TextFormField(controller: _sideEffects, maxLength: 4000, maxLines: 2, decoration: InputDecoration(labelText: _t('Nuspojave', 'Side effects'))),
        if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]),
    ))),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(_t('Odustani', 'Cancel'))),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_t('Sačuvaj', 'Save'))),
    ],
  );
}
