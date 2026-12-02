import 'dart:convert';

import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/profil_service.dart';
import '../services/saved_accounts_service.dart';

/// Thin controller: menyimpan status tampilan autentikasi dan
/// menjembatani View dengan AuthService (Supabase).
class AuthController extends ChangeNotifier {
  final AuthService _authService;
  final SavedAccountsService _savedAccountsService = SavedAccountsService();
  bool _isLoading = false;
  bool _showPassword = false;
  String? _errorMessage;
  bool _isLoggedIn = false;
  bool _isAdmin = false;
  String _currentEmail = '';
  String _currentName = '';

  AuthController({AuthService? authService})
      : _authService = authService ?? AuthService() {
    _syncUserFromSession();
  }

  Future<void> _syncUserFromSession() async {
    final user = _authService.currentUser;
    if (user != null) {
      _isLoggedIn = true;
      _currentEmail = user.email ?? _currentEmail;
      final metaName = user.userMetadata?['full_name'] as String?;
      if (metaName != null && metaName.isNotEmpty) {
        _currentName = metaName;
      } else if (user.email != null && user.email!.contains('@')) {
        _currentName = user.email!.split('@').first;
      }
      if (_authService.isAuthenticated) {
        _isAdmin = await _authService.fetchRole() == 'admin';
        notifyListeners();
      }
    }
  }

  bool get isLoading => _isLoading;
  bool get showPassword => _showPassword;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _isLoggedIn;
  bool get isAdmin => _isAdmin;
  String get currentEmail => _currentEmail;
  String get currentName => _currentName;

  void togglePasswordVisibility() {
    _showPassword = !_showPassword;
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    return _run(() async {
      final res = await _authService.login(email: email, password: password);
      final user = res.user;
      _isLoggedIn = true;
      _currentEmail = user?.email ?? email.trim();

      final metaName = user?.userMetadata?['full_name'] as String? ??
          user?.userMetadata?['name'] as String?;
      if (metaName != null && metaName.isNotEmpty) {
        _currentName = metaName;
      } else {
        _currentName = _currentEmail.contains('@')
            ? _currentEmail.split('@').first
            : _currentEmail;
      }
      _isAdmin = await _authService.fetchRole() == 'admin';
      final session = _authService.currentSession;
      if (session != null) {
        await _savedAccountsService.save(
          account: SavedAccount(email: _currentEmail, name: _currentName),
          session: jsonEncode(session.toJson()),
        );
      }
    });
  }

  Future<List<SavedAccount>> savedAccounts() => _savedAccountsService.list();

  Future<bool> switchAccount(SavedAccount account) async {
    final session = await _savedAccountsService.sessionFor(account.email);
    if (session == null) {
      _errorMessage = 'Sesi akun tidak tersedia. Silakan masuk lagi.';
      notifyListeners();
      return false;
    }
    return _run(() async {
      await _authService.setSession(session);
      await _syncUserFromSession();
    });
  }

  Future<void> removeSavedAccount(String email) =>
      _savedAccountsService.remove(email);

  Future<bool> register({
    required String email,
    required String password,
    String? name,
    String? username,
  }) async {
    return _run(() async {
      final res = await _authService.register(
        email: email,
        password: password,
        name: name,
        username: username,
      );
      final user = res.user;

      // Jika project Supabase mewajibkan konfirmasi email, session masih null.
      _isLoggedIn = res.session != null;
      _currentEmail = user?.email ?? email.trim();

      final metaName = user?.userMetadata?['full_name'] as String? ??
          user?.userMetadata?['name'] as String?;
      if (metaName != null && metaName.isNotEmpty) {
        _currentName = metaName;
      } else if (name != null && name.trim().isNotEmpty) {
        _currentName = name.trim();
      } else {
        _currentName = _currentEmail.contains('@')
            ? _currentEmail.split('@').first
            : _currentEmail;
      }
    });
  }

  Future<bool> sendResetLink(String email) async {
    return await _run(() => _authService.sendResetLink(email));
  }

  Future<bool> sendResetCode(String email) async {
    return await _run(() => _authService.sendResetCode(email));
  }

  Future<bool> verifyResetCode({
    required String email,
    required String code,
  }) async {
    return await _run(
      () => _authService.verifyResetCode(email: email, code: code),
    );
  }

  Future<bool> resetPassword(
      {required String password, required String confirmation}) async {
    return await _run(() => _authService.resetPassword(
        password: password, confirmation: confirmation));
  }

  Future<void> logout() async {
    await _run(() => _authService.logout());
    _isLoggedIn = false;
    _isAdmin = false;
    _currentEmail = '';
    _currentName = '';
    ProfilService.hapusCache();
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
