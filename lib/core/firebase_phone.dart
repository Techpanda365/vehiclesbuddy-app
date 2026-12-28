import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../app/app_controller.dart';
import '../app/routes.dart';
import '../data/repo.dart';

/// Firebase Phone Auth (Admin > Settings > Login OTP > Firebase ON ho tab)
///
///   1. Firebase khud SMS bhejta hai (Google ka bill, $300 credit se bhi)
///   2. User code daalta hai (Android par kai baar apne aap pakad leta hai)
///   3. Firebase ka ID token -> hamara server (/auth/firebase) -> server Google se check -> login
///   Kuch bhi fail -> app WhatsApp/SMS wale normal OTP par chali jaati hai.
enum FbKind { sent, auto, failed }

class FbStart {
  final FbKind kind;
  final String? verificationId, error;
  final int? resendToken;
  final PhoneAuthCredential? credential;
  const FbStart(this.kind, {this.verificationId, this.resendToken, this.credential, this.error});
}

class FirebasePhone {
  /// OTP screen khuli ho aur Android ne SMS apne aap pakad liya
  static final autoCredential = Rxn<PhoneAuthCredential>();

  static Future<FbStart> start(String mobile, {int? resendToken}) {
    final done = Completer<FbStart>();
    autoCredential.value = null;
    FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: '+91$mobile',
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: (cred) {
        if (!done.isCompleted) {
          done.complete(FbStart(FbKind.auto, credential: cred));
        } else {
          autoCredential.value = cred; // code bhejne ke baad pakda
        }
      },
      verificationFailed: (e) {
        debugPrint('Firebase phone failed: ${e.code} ${e.message}');
        if (!done.isCompleted) done.complete(FbStart(FbKind.failed, error: e.code));
      },
      codeSent: (id, token) {
        if (!done.isCompleted) done.complete(FbStart(FbKind.sent, verificationId: id, resendToken: token));
      },
      codeAutoRetrievalTimeout: (_) {},
    ).catchError((Object e) {
      if (!done.isCompleted) done.complete(FbStart(FbKind.failed, error: '$e'));
    });
    return done.future.timeout(const Duration(seconds: 40), onTimeout: () => const FbStart(FbKind.failed, error: 'timeout'));
  }

  static PhoneAuthCredential credential(String verificationId, String code) =>
      PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code);

  /// Credential -> Firebase sign-in -> ID token -> hamara login. Galat code par FirebaseAuthException
  static Future<void> login(PhoneAuthCredential cred) async {
    final auth = FirebaseAuth.instance;
    final res = await auth.signInWithCredential(cred);
    final idToken = await res.user?.getIdToken();
    if (idToken == null) throw FirebaseAuthException(code: 'no-token', message: 'Could not confirm your number.');
    try {
      final r = await AuthRepo.firebaseLogin(idToken);
      await AppCtrl.to.onLoggedIn(r.token, r.user);
      Get.offAllNamed(r.profileComplete ? Routes.home : Routes.completeProfile);
    } finally {
      await auth.signOut(); // Firebase sirf number check ke liye tha; login hamara token hai
    }
  }

  static String message(String? code) => switch (code) {
        'invalid-verification-code' => 'That code is wrong. Check the SMS and try again.',
        'session-expired' || 'code-expired' => 'This code has expired. Tap resend.',
        'too-many-requests' => 'Too many tries. Please wait a little.',
        _ => 'Could not verify. Please try again.',
      };
}
