import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:flutter/material.dart';

/// Показывает [child] только при наличии права [permission]
/// (например, `checking_account_pko.approve`).
class MoneyApprovePermissionGate extends StatefulWidget {
  final String permission;
  final Widget child;

  const MoneyApprovePermissionGate({
    super.key,
    required this.permission,
    required this.child,
  });

  @override
  State<MoneyApprovePermissionGate> createState() =>
      _MoneyApprovePermissionGateState();
}

class _MoneyApprovePermissionGateState
    extends State<MoneyApprovePermissionGate> {
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    try {
      final hasPermission = await ApiService().hasPermission(widget.permission);
      if (mounted) setState(() => _hasPermission = hasPermission);
    } catch (e) {
      debugPrint('Ошибка при проверке права на проведение документа: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _hasPermission ? widget.child : const SizedBox.shrink();
  }
}
