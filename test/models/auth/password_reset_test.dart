import 'package:crm_task_manager/models/auth/password_reset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reset code is exactly six digits', () {
    expect(isValidResetCode('123456'), isTrue);
    expect(isValidResetCode(' 123456 '), isTrue);
    expect(isValidResetCode('1234'), isFalse);
    expect(isValidResetCode('1234567'), isFalse);
    expect(isValidResetCode('12a456'), isFalse);
  });

  test('wrong or expired code is 422 without field errors', () {
    final error = authApiException(
      422,
      {'message': 'Неверный или просроченный код. Запросите новый код.'},
      fallback: 'password_change_error',
    );

    expect(error.isInvalidCode, isTrue);
    expect(error.isRateLimited, isFalse);
    expect(error.messageIsKey, isFalse);
    expect(error.message, 'Неверный или просроченный код. Запросите новый код.');
  });

  test('wrong code without readable text falls back to translation key', () {
    final error = authApiException(
      422,
      {'message': 'The given data was invalid.', 'errors': {'code': []}},
      fallback: 'password_change_error',
    );

    expect(error.isInvalidCode, isTrue);
    expect(error.messageIsKey, isTrue);
    expect(error.message, 'invalid_or_expired_code');
  });

  test('password field error is not an invalid code', () {
    final error = authApiException(
      422,
      {
        'message': 'The given data was invalid.',
        'errors': {
          'password': ['Пароль должен быть не короче 8 символов'],
        },
      },
      fallback: 'password_change_error',
    );

    expect(error.isInvalidCode, isFalse);
    expect(error.message, 'Пароль должен быть не короче 8 символов');
  });

  test('429 is rate limited', () {
    final error = authApiException(
      429,
      {'message': 'Too Many Attempts.'},
      fallback: 'forgot_password_error',
    );

    expect(error.isRateLimited, isTrue);
    expect(error.isInvalidCode, isFalse);
  });

  test('success response is result Success with empty errors', () {
    expect(
      passwordApiSucceeded(200, {'result': 'Success', 'errors': null}),
      isTrue,
    );
    expect(
      passwordApiSucceeded(422, {
        'message': 'The given data was invalid.',
        'errors': {
          'current_password': ['Неверный текущий пароль'],
        },
      }),
      isFalse,
    );
    expect(
      passwordApiErrorText({
        'message': 'The given data was invalid.',
        'errors': {
          'current_password': ['Неверный текущий пароль'],
        },
      }),
      'Неверный текущий пароль',
    );
    expect(
      passwordApiErrorText({'errors': null}, fallback: 'password_change_error'),
      'password_change_error',
    );
  });
}
