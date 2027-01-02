import 'package:farmyerng/data/google_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

void main() {
  test('closing the account picker is a silent cancel', () {
    for (final description in [
      null,
      'activity is cancelled by the user.',
      '[16] Cancelled by user.',
    ]) {
      expect(
        isGoogleCancellation(
          GoogleSignInException(
            code: GoogleSignInExceptionCode.canceled,
            description: description,
          ),
        ),
        isTrue,
        reason: '$description',
      );
    }
  });

  test('a rejected app is an error even though Android says canceled', () {
    const e = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
      description: '[16] Account reauth failed.',
    );
    expect(isGoogleCancellation(e), isFalse);
    expect(googleErrorMessage(e), contains('Google couldn’t sign you in'));
  });

  test('other failures keep their own messages', () {
    const e = GoogleSignInException(
      code: GoogleSignInExceptionCode.interrupted,
    );
    expect(isGoogleCancellation(e), isFalse);
    expect(
      googleErrorMessage(e),
      'Google sign-in was interrupted. Please try again.',
    );
  });
}
