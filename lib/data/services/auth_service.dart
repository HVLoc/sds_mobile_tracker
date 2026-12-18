import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Authentication service supporting Email/Password and Google Sign-In
/// across Mobile and Web platforms.
class AuthService extends GetxService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _googleInitialized = false;

  /// Emits authentication state changes from Firebase Auth.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Returns the currently signed-in [User], or `null` if signed out.
  User? get currentUser => _auth.currentUser;

  /// Initializes platform-specific sign-in dependencies.
  ///
  /// Skips [GoogleSignIn.instance.initialize] on Web because Web uses
  /// `signInWithPopup` and initializing without a web clientId can hang DWDS.
  Future<AuthService> init() async {
    await _ensureGoogleInitialized();
    return this;
  }

  static const String _googleServerClientId =
      '764726120682-fvv6bpke56cvv3p3ukjfslub74h8ako7.apps.googleusercontent.com';

  Future<void> _ensureGoogleInitialized() async {
    if (!kIsWeb && !_googleInitialized) {
      await GoogleSignIn.instance.initialize(
        serverClientId: _googleServerClientId,
      );
      _googleInitialized = true;
    }
  }

  /// Signs in an existing user using email and password.
  Future<UserCredential> signInWithEmail(String email, String password) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Registers a new user with email, password, and display name.
  Future<UserCredential> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final trimmedName = displayName.trim();
    if (trimmedName.isNotEmpty && credential.user != null) {
      await credential.user!.updateDisplayName(trimmedName);
    }
    return credential;
  }

  /// Signs in using Google Sign-In (`authenticate` on mobile, popup on web).
  ///
  /// Returns `null` if the user cancels the Google Sign-In flow.
  Future<UserCredential?> signInWithGoogle() async {
    if (kIsWeb) {
      final authProvider = GoogleAuthProvider();
      return _auth.signInWithPopup(authProvider);
    }

    await _ensureGoogleInitialized();
    try {
      final googleUser = await GoogleSignIn.instance.authenticate();
      final googleAuth = googleUser.authentication;
      if (googleAuth.idToken == null || googleAuth.idToken!.isEmpty) {
        throw StateError(
          'Không nhận được Google idToken. Vui lòng kiểm tra SHA-1 trong Firebase Console.',
        );
      }
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      return _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code.name == 'canceled') {
        return null;
      }
      rethrow;
    }
  }

  /// Signs out from Google Sign-In (mobile only) and Firebase Auth.
  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await _ensureGoogleInitialized();
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Always proceed to Firebase Auth sign-out even if Google Sign-In fails.
      }
    }
    await _auth.signOut();
  }
}
