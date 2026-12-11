import 'package:bloc/bloc.dart';
import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/auth_bloc_pin/forgot_auth_event.dart';
import 'package:crm_task_manager/bloc/auth_bloc_pin/forgot_auth_state.dart';

/// «Забыли PIN»: код уходит на почту, проверяет его сервер.
class ForgotPinBloc extends Bloc<ForgotPinEvent, ForgotPinState> {
  final ApiService apiService;

  ForgotPinBloc({required this.apiService}) : super(ForgotPinInitial()) {
    on<RequestForgotPin>(_onRequestForgotPin);
    on<VerifyForgotPinCode>(_onVerifyForgotPinCode);
  }

  Future<void> _onRequestForgotPin(
    RequestForgotPin event,
    Emitter<ForgotPinState> emit,
  ) async {
    emit(ForgotPinLoading());
    try {
      await apiService.forgotPin(event.login);
      emit(ForgotPinCodeSent());
    } catch (error) {
      emit(ForgotPinFailure(error));
    }
  }

  Future<void> _onVerifyForgotPinCode(
    VerifyForgotPinCode event,
    Emitter<ForgotPinState> emit,
  ) async {
    emit(ForgotPinLoading());
    try {
      await apiService.verifyForgotPin(login: event.login, code: event.code);
      emit(ForgotPinVerified());
    } catch (error) {
      emit(ForgotPinFailure(error));
    }
  }
}
