import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(passwordHasherProvider),
    ref.watch(auditServiceProvider),
  ),
);

enum AuthStatus { unknown, needsSetup, loggedOut, loggedIn, error }

class AuthState {
  const AuthState(this.status, {this.user, this.message});

  const AuthState.unknown() : this(AuthStatus.unknown);

  final AuthStatus status;
  final AppUser? user;
  final String? message;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_init);
    return const AuthState.unknown();
  }

  Future<void> _init() async {
    try {
      final hasUsers = await ref.read(authRepositoryProvider).hasUsers();
      state = AuthState(
        hasUsers ? AuthStatus.loggedOut : AuthStatus.needsSetup,
      );
    } catch (e) {
      state = AuthState(AuthStatus.error, message: e.toString());
    }
  }

  Future<void> retry() async {
    state = const AuthState.unknown();
    await _init();
  }

  Future<void> setup({
    required String businessName,
    required String fullName,
    required String username,
    required String password,
  }) async {
    final user = await ref.read(authRepositoryProvider).createInitialAdmin(
          businessName: businessName,
          fullName: fullName,
          username: username,
          password: password,
        );
    state = AuthState(AuthStatus.loggedIn, user: user);
  }

  Future<void> login(String username, String password) async {
    final user =
        await ref.read(authRepositoryProvider).login(username, password);
    state = AuthState(AuthStatus.loggedIn, user: user);
  }

  Future<void> logout() async {
    final user = state.user;
    if (user != null) {
      await ref.read(authRepositoryProvider).recordLogout(user);
    }
    state = const AuthState(AuthStatus.loggedOut);
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Maps an authentication failure to its localisation key.
String authFailureKey(AuthFailure failure) => switch (failure) {
      AuthFailure.invalidInput => 'err_invalid_input',
      AuthFailure.weakPassword => 'err_weak_password',
      AuthFailure.invalidCredentials => 'err_invalid_credentials',
      AuthFailure.accountLocked => 'err_account_locked',
      AuthFailure.accountInactive => 'err_account_inactive',
      AuthFailure.setupAlreadyDone => 'err_setup_done',
    };
