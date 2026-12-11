import 'package:equatable/equatable.dart';

abstract class ForgotPinState extends Equatable {
  @override
  List<Object?> get props => [];
}

class ForgotPinInitial extends ForgotPinState {}

class ForgotPinLoading extends ForgotPinState {}

/// Письмо отправлено. Почту сервер не возвращает.
class ForgotPinCodeSent extends ForgotPinState {}

/// Сервер принял код, можно задавать новый PIN.
class ForgotPinVerified extends ForgotPinState {}

class ForgotPinFailure extends ForgotPinState {
  final Object error;

  ForgotPinFailure(this.error);

  @override
  List<Object?> get props => [error];
}
