import 'package:crm_task_manager/models/auth/password_reset.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/utils/user_friendly_error.dart';

/// Текст ошибки входа и восстановления для снекбара.
String authErrorText(AppLocalizations localizations, Object error) {
  if (error is AuthApiException) {
    if (error.isRateLimited) {
      return localizations.translate('too_many_attempts');
    }
    if (error.messageIsKey) return localizations.translate(error.message);
    return error.message;
  }
  return friendlyError(error);
}
