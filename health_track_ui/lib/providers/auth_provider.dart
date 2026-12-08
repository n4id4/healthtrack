import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/user_model.dart';
import '../models/login_request.dart';
import '../models/register_request.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;

  AuthProvider({AuthService? authService})
    : _authService = authService ?? AuthService() {
    _loadUserFromStorage();
  }

  Future<void> _loadUserFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString('user');

      if (userJson != null) {
        final userData = jsonDecode(userJson);
        final user = UserModel.fromJson(userData);

        // Provjeri da li je token istekao
        if (user.expiresAt.isAfter(DateTime.now())) {
          _currentUser = user;
          notifyListeners();
        } else {
          // Token je istekao, očisti storage
          await _clearStorage();
        }
      }
    } catch (e) {
      debugPrint('Greška pri učitavanju korisnika: $e');
    }
  }

  Future<void> _saveUserToStorage(UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user', jsonEncode(user.toJson()));
    } catch (e) {
      debugPrint('Greška pri čuvanju korisnika: $e');
    }
  }

  Future<void> _clearStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
    } catch (e) {
      debugPrint('Greška pri brisanju podataka: $e');
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final request = LoginRequest(email: email, password: password);
      final user = await _authService.login(request);

      _currentUser = user;
      await _saveUserToStorage(user);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(RegisterRequest request) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.register(request);

      _currentUser = user;
      await _saveUserToStorage(user);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> updateCurrentUserName({
    required String firstName,
    required String lastName,
    String? specialization,
  }) async {
    final currentUser = _currentUser;
    if (currentUser == null) return;

    final updatedUser = UserModel(
      userId: currentUser.userId,
      email: currentUser.email,
      firstName: firstName,
      lastName: lastName,
      role: currentUser.role,
      specialization: specialization ?? currentUser.specialization,
      token: currentUser.token,
      expiresAt: currentUser.expiresAt,
    );
    _currentUser = updatedUser;
    await _saveUserToStorage(updatedUser);
    notifyListeners();
  }

  Future<bool> logout() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.logout();
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.remove('user')) {
        throw Exception('Could not clear the saved session.');
      }

      _currentUser = null;
      _errorMessage = null;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> clearAfterPasswordChange() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove('user')) {
      throw Exception('Could not clear the saved session.');
    }
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
