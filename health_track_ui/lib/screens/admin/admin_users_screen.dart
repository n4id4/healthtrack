import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../models/admin_user_model.dart';
import '../../services/admin_service.dart';

class AdminUsersScreen extends StatefulWidget {
  final String? initialRole;
  const AdminUsersScreen({super.key, this.initialRole});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _service = AdminService();
  final _searchController = TextEditingController();
  List<AdminUserModel> _users = [];
  String? _role;
  bool _loading = true;
  String? _error;

  bool get _bs => Localizations.localeOf(context).languageCode == 'bs';
  String _t(String bs, String en) => _bs ? bs : en;

  @override
  void initState() {
    super.initState();
    _role = widget.initialRole;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'Admin':
        return _t('Administrator', 'Administrator');
      case 'Doctor':
        return _t('Doktor', 'Doctor');
      case 'Patient':
        return _t('Pacijent', 'Patient');
      default:
        return role;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await _service.getUsers(
        role: _role,
        search: _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm([AdminUserModel? user]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _UserFormDialog(
        user: user,
        service: _service,
        bs: _bs,
      ),
    );
    if (saved == true) {
      _snack(user == null
          ? _t('Korisnik je dodan.', 'User created.')
          : _t('Korisnik je ažuriran.', 'User updated.'));
      _load();
    }
  }

  Future<void> _deactivate(AdminUserModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Deaktivacija naloga', 'Deactivate account')),
        content: Text(_t(
          'Korisnik ${user.fullName} više neće moći pristupiti sistemu. Podaci ostaju sačuvani. Nastaviti?',
          '${user.fullName} will no longer be able to sign in. Data is kept. Continue?',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t('Odustani', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('Deaktiviraj', 'Deactivate')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deactivateUser(user.id);
      _snack(_t('Nalog je deaktiviran.', 'Account deactivated.'));
      _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _reactivate(AdminUserModel user) async {
    try {
      await _service.updateUser(user.id, {
        'firstName': user.firstName,
        'lastName': user.lastName,
        'dateOfBirth': (user.dateOfBirth ?? DateTime(2000)).toIso8601String(),
        'address': user.address,
        'phoneNumber': user.phoneNumber,
        'isActive': true,
        'gender': user.gender,
        'emergencyContact': user.emergencyContact,
        'bloodType': user.bloodType,
        'specialization': user.specialization,
        'department': user.department,
      });
      _snack(_t('Nalog je aktiviran.', 'Account activated.'));
      _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_t('Korisnici', 'Users'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.person_add),
        label: Text(_t('Dodaj korisnika', 'Add user')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: _t('Pretraga po imenu ili emailu',
                          'Search by name or email'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _load(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _load,
                  child: Text(_t('Traži', 'Search')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final role in <String?>[null, 'Admin', 'Doctor', 'Patient'])
                    ChoiceChip(
                      label: Text(role == null
                          ? _t('Svi', 'All')
                          : _roleLabel(role)),
                      selected: _role == role,
                      onSelected: (_) {
                        setState(() => _role = role);
                        _load();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _load,
              child: Text(_t('Pokušaj ponovo', 'Retry')),
            ),
          ],
        ),
      );
    }
    if (_users.isEmpty) {
      return Center(child: Text(_t('Nema korisnika.', 'No users found.')));
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: _users.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final u = _users[i];
        final detail = [
          u.email,
          if ((u.specialization ?? '').isNotEmpty) u.specialization!,
          if ((u.department ?? '').isNotEmpty) u.department!,
        ].join(' · ');
        return ListTile(
          leading: CircleAvatar(
            child: Text(
              '${u.firstName.isEmpty ? '?' : u.firstName[0]}'
              '${u.lastName.isEmpty ? '' : u.lastName[0]}',
            ),
          ),
          title: Text(
            u.fullName,
            style: u.isActive
                ? null
                : const TextStyle(decoration: TextDecoration.lineThrough),
          ),
          subtitle: Text(
            '${_roleLabel(u.role)}'
            '${u.isActive ? '' : ' · ${_t('deaktiviran', 'inactive')}'}\n$detail',
          ),
          isThreeLine: true,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: _t('Uredi', 'Edit'),
                icon: const Icon(Icons.edit),
                onPressed: () => _openForm(u),
              ),
              u.isActive
                  ? IconButton(
                      tooltip: _t('Deaktiviraj', 'Deactivate'),
                      icon: const Icon(Icons.person_off),
                      onPressed: () => _deactivate(u),
                    )
                  : IconButton(
                      tooltip: _t('Aktiviraj', 'Activate'),
                      icon: const Icon(Icons.how_to_reg),
                      onPressed: () => _reactivate(u),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _UserFormDialog extends StatefulWidget {
  final AdminUserModel? user;
  final AdminService service;
  final bool bs;
  const _UserFormDialog({
    required this.user,
    required this.service,
    required this.bs,
  });

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _emergency;
  late final TextEditingController _blood;
  late final TextEditingController _spec;
  late final TextEditingController _dept;
  late final TextEditingController _gender;
  late String _role;
  late bool _isActive;
  DateTime? _dob;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.user != null;
  String _t(String bs, String en) => widget.bs ? bs : en;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _email = TextEditingController(text: u?.email);
    _password = TextEditingController();
    _first = TextEditingController(text: u?.firstName);
    _last = TextEditingController(text: u?.lastName);
    _phone = TextEditingController(text: u?.phoneNumber);
    _address = TextEditingController(text: u?.address);
    _emergency = TextEditingController(text: u?.emergencyContact);
    _blood = TextEditingController(text: u?.bloodType);
    _spec = TextEditingController(text: u?.specialization);
    _dept = TextEditingController(text: u?.department);
    _gender = TextEditingController(text: u?.gender);
    _role = u?.role ?? 'Patient';
    _isActive = u?.isActive ?? true;
    _dob = u?.dateOfBirth;
  }

  @override
  void dispose() {
    for (final c in [
      _email, _password, _first, _last, _phone, _address,
      _emergency, _blood, _spec, _dept, _gender,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? _t('Obavezno polje', 'Required') : null;

  String? _nullIfEmpty(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_dob == null) {
      setState(() => _error = _t('Odaberite datum rođenja.', 'Pick a date of birth.'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final body = <String, dynamic>{
      'firstName': _first.text.trim(),
      'lastName': _last.text.trim(),
      'dateOfBirth': _dob!.toIso8601String(),
      'address': _nullIfEmpty(_address),
      'phoneNumber': _nullIfEmpty(_phone),
      'gender': _nullIfEmpty(_gender),
      'emergencyContact': _nullIfEmpty(_emergency),
      'bloodType': _nullIfEmpty(_blood),
      'specialization': _nullIfEmpty(_spec),
      'department': _nullIfEmpty(_dept),
    };

    try {
      if (_isEdit) {
        body['isActive'] = _isActive;
        body['newPassword'] = _nullIfEmpty(_password);
        await widget.service.updateUser(widget.user!.id, body);
      } else {
        body['email'] = _email.text.trim();
        body['password'] = _password.text;
        body['role'] = _role;
        await widget.service.createUser(body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? Function(String?)? validator,
    bool obscure = false,
    bool enabled = true,
    TextInputType? type,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        obscureText: obscure,
        enabled: enabled,
        keyboardType: type,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit
          ? _t('Uredi korisnika', 'Edit user')
          : _t('Novi korisnik', 'New user')),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_isEdit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: _role,
                      decoration: InputDecoration(
                        labelText: _t('Uloga', 'Role'),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const ['Patient', 'Doctor', 'Admin']
                          .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) => setState(() => _role = v ?? 'Patient'),
                    ),
                  ),
                _field(_email, 'Email',
                    enabled: !_isEdit,
                    type: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@'))
                        ? _t('Neispravan email', 'Invalid email')
                        : null),
                _field(
                  _password,
                  _isEdit
                      ? _t('Nova lozinka (opcionalno)', 'New password (optional)')
                      : _t('Lozinka', 'Password'),
                  obscure: true,
                  validator: (v) {
                    if (_isEdit && (v == null || v.isEmpty)) return null;
                    return (v == null || v.length < 6)
                        ? _t('Najmanje 6 znakova', 'At least 6 characters')
                        : null;
                  },
                ),
                _field(_first, _t('Ime', 'First name'), validator: _required),
                _field(_last, _t('Prezime', 'Last name'), validator: _required),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton.icon(
                    onPressed: _pickDob,
                    icon: const Icon(Icons.cake),
                    label: Text(_dob == null
                        ? _t('Datum rođenja', 'Date of birth')
                        : DateFormat('dd.MM.yyyy').format(_dob!)),
                  ),
                ),
                _field(_phone, _t('Telefon', 'Phone'), type: TextInputType.phone),
                _field(_address, _t('Adresa', 'Address')),
                if (_role == 'Patient') ...[
                  _field(_gender, _t('Spol', 'Gender')),
                  _field(_emergency, _t('Kontakt za hitne slučajeve', 'Emergency contact')),
                  _field(_blood, _t('Krvna grupa', 'Blood type')),
                ],
                if (_role == 'Doctor') ...[
                  _field(_spec, _t('Specijalizacija', 'Specialization')),
                  _field(_dept, _t('Odjel', 'Department')),
                ],
                if (_isEdit)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('Aktivan nalog', 'Active account')),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(_t('Odustani', 'Cancel')),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_t('Sačuvaj', 'Save')),
        ),
      ],
    );
  }
}
