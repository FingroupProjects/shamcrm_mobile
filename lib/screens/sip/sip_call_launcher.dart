import 'package:crm_task_manager/screens/sip/sip_screen.dart';
import 'package:crm_task_manager/screens/sip/sip_service.dart';
import 'package:crm_task_manager/screens/sip/sip_state.dart';
import 'package:flutter/material.dart';

/// Звонок через CRM-телефонию доступен только при активной SIP-регистрации.
bool canCallThroughCrmTelephony([SipService? sipService]) {
  final service = sipService ?? SipService();
  return service.state.registrationStatus ==
      SipRegistrationUiStatus.registered;
}

/// Набирает номер через CRM-телефонию (SipScreen).
Future<void> startCrmTelephonyCall(
  BuildContext context, {
  required String phoneNumber,
  String? clientName,
  SipService? sipService,
}) async {
  final service = sipService ?? SipService();
  final name = (clientName ?? '').trim();
  final displayName =
      name.isEmpty || name.toLowerCase() == 'неизвестно' ? phoneNumber : name;

  if (service.isSipScreenVisible || !service.claimSipScreenOpen()) {
    await service.makeCallTo(phoneNumber, displayName: displayName);
    return;
  }

  try {
    // SipScreen must be visible before the INVITE starts, otherwise
    // SipCallOverlayHost races it and the call ends with HANGUP reason=flutter.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SipScreen(
          autoCallNumber: phoneNumber,
          autoCallDisplayName: displayName,
        ),
        fullscreenDialog: true,
        settings: const RouteSettings(name: '/sip_call'),
      ),
    );
  } finally {
    service.releaseSipScreenOpenClaim();
  }
}
