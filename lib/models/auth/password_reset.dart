import 'package:flutter/services.dart';

/// Код из письма: ровно 6 цифр. Сервер проверяет его сам,
/// в ответах `/forgot-password` и `/forgotPin` кода нет.
const int resetCodeLength = 6;

/// Минимальная длина пароля, которую принимает сервер.
const int minPasswordLength = 8;

/// Повторная отправка кода блокируется на это время после каждой отправки.
const Duration resendCodeCooldown = Duration(seconds: 60);

final List<TextInputFormatter> resetCodeInputFormatters = [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(resetCodeLength),
];

bool isValidResetCode(String value) =>
    RegExp('^\\d{$resetCodeLength}\$').hasMatch(value.trim());

/// Ошибка эндпоинтов входа и восстановления.
/// [message] — текст сервера или ключ перевода из [fallback].
class AuthApiException implements Exception {
  final int statusCode;
  final String message;

  /// Сервер не прислал понятного текста, в [message] лежит ключ перевода.
  final bool messageIsKey;

  /// 422 без ошибок полей пароля/почты/логина: код неверный, истёк
  /// или исчерпаны 5 попыток. Нужен новый код.
  final bool isInvalidCode;

  const AuthApiException({
    required this.statusCode,
    required this.message,
    this.messageIsKey = false,
    this.isInvalidCode = false,
  });

  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

AuthApiException authApiException(
  int statusCode,
  Object? decoded, {
  required String fallback,
}) {
  final errors = decoded is Map ? decoded['errors'] : null;
  final hasInputFieldError = errors is Map &&
      errors.keys.any((key) => _inputFields.contains(key.toString()));
  final isInvalidCode = statusCode == 422 && !hasInputFieldError;
  final message = passwordApiErrorText(
    decoded,
    fallback: isInvalidCode ? 'invalid_or_expired_code' : fallback,
  );
  return AuthApiException(
    statusCode: statusCode,
    message: message,
    messageIsKey: message == fallback || message == 'invalid_or_expired_code',
    isInvalidCode: isInvalidCode,
  );
}

const Set<String> _inputFields = {
  'email',
  'login',
  'current_password',
  'password',
  'password_confirmation',
};

/// `changePassword`, `forgot-password`, `reset-password` и `forgotPin`
/// отвечают `{ "result": "Success", "errors": null }`.
bool passwordApiSucceeded(int statusCode, Object? decoded) {
  if (statusCode != 200 && statusCode != 201) return false;
  if (decoded is! Map) return false;

  if (_hasErrors(decoded['errors'])) return false;

  final result = decoded['result'];
  if (result is String) return result.toLowerCase() == 'success';
  return result == true;
}

/// Берём первую ошибку поля. Общее "The given data was invalid." менее полезно.
String passwordApiErrorText(
  Object? decoded, {
  String fallback = 'password_change_error',
}) {
  if (decoded is Map) {
    final fieldError = _firstError(decoded['errors']);
    if (fieldError != null && fieldError.isNotEmpty) return fieldError;

    final message = decoded['message']?.toString().trim() ?? '';
    if (message.isNotEmpty && !_isGenericValidationMessage(message)) {
      return message;
    }
  }
  return fallback;
}

bool _hasErrors(Object? errors) {
  if (errors == null || errors == false) return false;
  if (errors is String) return errors.trim().isNotEmpty;
  if (errors is List) return errors.isNotEmpty;
  if (errors is Map) return errors.isNotEmpty;
  return true;
}

String? _firstError(Object? errors) {
  if (errors is List) {
    for (final item in errors) {
      final text = item?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }
  if (errors is String) {
    final text = errors.trim();
    return text.isEmpty ? null : text;
  }
  if (errors is Map) {
    for (final value in errors.values) {
      final nested = _firstError(value);
      if (nested != null && nested.isNotEmpty) return nested;
    }
  }
  return null;
}

bool _isGenericValidationMessage(String message) {
  final lower = message.toLowerCase();
  return lower == 'the given data was invalid.' ||
      lower == 'validation failed' ||
      lower == 'unprocessable entity';
}
