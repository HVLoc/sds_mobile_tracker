import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../data/services/auth_service.dart';
import '../../routes/app_routes.dart';

/// Controller managing Email/Password and Google authentication state.
class AuthController extends GetxController {
  AuthController({AuthService? authService})
    : _authService = authService ?? Get.find<AuthService>();

  final AuthService _authService;

  final RxBool isLoading = false.obs;
  final RxBool isRegisterMode = false.obs;
  final RxnString errorMessage = RxnString();

  /// Toggles between Sign In and Register mode and clears any prior error.
  void toggleMode() {
    isRegisterMode.value = !isRegisterMode.value;
    errorMessage.value = null;
  }

  /// Submits Email/Password sign-in or registration based on [isRegisterMode].
  Future<void> submitEmailAuth({
    required String email,
    required String password,
    String displayName = '',
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      errorMessage.value = 'Vui lòng nhập đầy đủ email và mật khẩu.';
      return;
    }

    isLoading.value = true;
    errorMessage.value = null;

    try {
      if (isRegisterMode.value) {
        await _authService.registerWithEmail(
          trimmedEmail,
          password,
          displayName,
        );
      } else {
        await _authService.signInWithEmail(trimmedEmail, password);
      }
      unawaited(Get.offAllNamed<dynamic>(AppRoutes.shell));
    } on FirebaseAuthException catch (e) {
      errorMessage.value = _mapFirebaseAuthError(e);
    } catch (_) {
      errorMessage.value = 'Đăng nhập thất bại. Vui lòng thử lại.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Triggers Google Sign-In and navigates to the main shell on success.
  Future<void> signInWithGoogle() async {
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final credential = await _authService.signInWithGoogle();
      if (credential != null) {
        unawaited(Get.offAllNamed<dynamic>(AppRoutes.shell));
      }
    } on FirebaseAuthException catch (e) {
      errorMessage.value = _mapFirebaseAuthError(e);
    } on GoogleSignInException catch (e) {
      errorMessage.value =
          'Đăng nhập Google thất bại (${e.code.name}): ${e.description ?? 'Vui lòng kiểm tra cấu hình OAuth / SHA-1 trên Firebase.'}';
    } catch (e) {
      errorMessage.value = 'Đăng nhập Google thất bại: $e';
    } finally {
      isLoading.value = false;
    }
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Địa chỉ email không hợp lệ.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không chính xác.';
      case 'email-already-in-use':
        return 'Email này đã được đăng ký.';
      case 'weak-password':
        return 'Mật khẩu quá yếu (tối thiểu 6 ký tự).';
      case 'network-request-failed':
        return 'Không có kết nối mạng. Vui lòng kiểm tra lại.';
      case 'too-many-requests':
        return 'Quá nhiều lần thử. Vui lòng đợi một lát rồi thử lại.';
      default:
        return e.message ?? 'Xác thực thất bại. Vui lòng thử lại.';
    }
  }
}
