import 'package:equatable/equatable.dart';

abstract class ForgotPinEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

class RequestForgotPin extends ForgotPinEvent {
  final String login;

  RequestForgotPin({required this.login});

  @override
  List<Object?> get props => [login];
}

class VerifyForgotPinCode extends ForgotPinEvent {
  final String login;
  final String code;

  VerifyForgotPinCode({required this.login, required this.code});

  @override
  List<Object?> get props => [login, code];
}
