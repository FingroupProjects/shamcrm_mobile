import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:flutter/material.dart';

/// Нижняя панель создания денежного документа: «Провести» + «Сохранить»,
/// как при создании реализации. «Провести» видна только при наличии
/// [approvePermission].
class MoneyDocumentCreateActions extends StatefulWidget {
  final String approvePermission;
  final bool isLoading;
  final VoidCallback onApprove;
  final VoidCallback onSave;

  const MoneyDocumentCreateActions({
    super.key,
    required this.approvePermission,
    required this.isLoading,
    required this.onApprove,
    required this.onSave,
  });

  @override
  State<MoneyDocumentCreateActions> createState() =>
      _MoneyDocumentCreateActionsState();
}

class _MoneyDocumentCreateActionsState
    extends State<MoneyDocumentCreateActions> {
  static const _approveColor = Color(0xff16A34A);
  static const _disabledColor = Color(0xff6B7280);

  bool _hasApprovePermission = false;

  @override
  void initState() {
    super.initState();
    _checkApprovePermission();
  }

  Future<void> _checkApprovePermission() async {
    try {
      final hasPermission =
          await ApiService().hasPermission(widget.approvePermission);
      if (mounted) setState(() => _hasApprovePermission = hasPermission);
    } catch (e) {
      debugPrint('Ошибка при проверке права на проведение документа: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final localizations = AppLocalizations.of(context)!;
    final isLoading = widget.isLoading;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfacePrimary,
        boxShadow: [
          BoxShadow(
            color: colors.shadow,
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_hasApprovePermission) ...[
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    border: Border.all(color: _approveColor, width: 1.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: isLoading ? null : widget.onApprove,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: isLoading ? _disabledColor : _approveColor,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                localizations.translate('save_and_approve'),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Gilroy',
                                  fontWeight: FontWeight.w600,
                                  color: isLoading
                                      ? _disabledColor
                                      : _approveColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: isLoading ? null : widget.onSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.buttonPrimaryBg,
                    disabledBackgroundColor: colors.borderSubtle,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                colors.buttonPrimaryFg),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.save_outlined,
                                color: colors.buttonPrimaryFg, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              localizations.translate('save'),
                              style: TextStyle(
                                fontSize: 14,
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w600,
                                color: colors.buttonPrimaryFg,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
