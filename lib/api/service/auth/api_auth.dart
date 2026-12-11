part of '../api_service.dart';

extension ApiAuthX on ApiService {
  Future<LoginResponse> login(LoginModel loginModel) async {
    debugPrint('ApiService: Starting login process');
    debugPrint('ApiService: Login model: ${json.encode(loginModel.toJson())}');

    final organizationId = await getSelectedOrganization();
    debugPrint('ApiService: Using organization_id: $organizationId');

    // Проверяем baseUrl перед запросом
    if (baseUrl == null) {
      debugPrint('ApiService: baseUrl is null, trying to initialize');
      await _initializeIfDomainExists();
      if (baseUrl == null) {
        throw Exception('Failed to initialize baseUrl for login');
      }
    }
    debugPrint('ApiService: Current baseUrl: $baseUrl');

    final response = await _postRequest(
      '/login${organizationId != null ? '?organization_id=$organizationId' : ''}',
      loginModel.toJson(),
    );

    if (kDebugMode) {
      debugPrint('ApiService: login - Response: ${response.body}');
    }

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final loginResponse = LoginResponse.fromJson(data);

      await _saveToken(loginResponse.token);
      await savePermissions(loginResponse.permissions);
      // Почта — активный вход. Старые QR-ключи не должны перехватывать
      // add-fcm-token у другого экземпляра ApiService.
      await clearQrDomainData();
      await alignEnteredDomainWithVerifiedEmail();
      await bindActiveSessionBaseUrl();

      // Проверяем organization_id из ответа
      String? effectiveOrgId = loginResponse.organizationId;
      if (effectiveOrgId != null && effectiveOrgId.isNotEmpty) {
        await saveSelectedOrganization(effectiveOrgId);
        if (kDebugMode) {
          debugPrint(
              'ApiService: login - Saved organization_id from response: $effectiveOrgId');
        }
      } else {
        if (kDebugMode) {
          debugPrint(
              'ApiService: login - Warning: organization_id is null, trying /organization');
        }
        // Пробуем получить organization_id из /organization
        try {
          final organizationsResponse = await _getRequest('/organization');
          if (organizationsResponse.statusCode == 200) {
            final organizations = json.decode(organizationsResponse.body);
            if (kDebugMode) {
              debugPrint(
                  'ApiService: login - /organization response: $organizations');
            }
            if (organizations is List && organizations.isNotEmpty) {
              effectiveOrgId = organizations[0]['id']?.toString();
              if (effectiveOrgId != null && effectiveOrgId.isNotEmpty) {
                await saveSelectedOrganization(effectiveOrgId);
                if (kDebugMode) {
                  debugPrint(
                      'ApiService: login - Saved organization_id from /organization: $effectiveOrgId');
                }
              } else {
                effectiveOrgId = '1'; // Дефолт id = 1
                await saveSelectedOrganization(effectiveOrgId);
                if (kDebugMode) {
                  debugPrint(
                      'ApiService: login - No valid organization_id, using default: $effectiveOrgId');
                }
              }
            } else {
              effectiveOrgId = '1'; // Дефолт id = 1
              await saveSelectedOrganization(effectiveOrgId);
              if (kDebugMode) {
                debugPrint(
                    'ApiService: login - Empty organizations list, using default: $effectiveOrgId');
              }
            }
          } else {
            effectiveOrgId = '1'; // Дефолт id = 1
            await saveSelectedOrganization(effectiveOrgId);
            if (kDebugMode) {
              debugPrint(
                  'ApiService: login - Failed to fetch /organization, using default: $effectiveOrgId');
            }
          }
        } catch (e) {
          effectiveOrgId = '1'; // Дефолт id = 1
          await saveSelectedOrganization(effectiveOrgId);
          if (kDebugMode) {
            debugPrint(
                'ApiService: login - Exception fetching /organization: $e, using default: $effectiveOrgId');
          }
        }
      }

      debugPrint('ApiService: Login successful, token saved');
      return loginResponse;
    } else {
      if (kDebugMode) {
        debugPrint(
            'ApiService: login - Error: Status ${response.statusCode}, Body: ${response.body}');
      }

      // 5 неудачных попыток на логин или 30 с одного IP за минуту.
      // Повторять запрос автоматически нельзя.
      if (response.statusCode == 429) {
        throw const AuthApiException(
          statusCode: 429,
          message: 'too_many_attempts',
          messageIsKey: true,
        );
      }

      // Извлекаем сообщение об ошибке из ответа сервера
      String errorMessage = 'Неправильный Логин или Пароль!';
      try {
        final errorData = json.decode(response.body);
        if (errorData['message'] != null) {
          errorMessage = errorData['message'].toString();
        }
      } catch (e) {
        debugPrint('ApiService: login - Error parsing error response: $e');
      }

      throw Exception('$errorMessage Status: ${response.statusCode}');
    }
  }

  Future<void> savePermissions(List<String> permissions) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('permissions', permissions);
    // Строка в списке прав открывает поле сразу.
    // Нет строки здесь — не закрываем: это решает только /get-user-data.
    if (ChangeLeadManagerStore.allowsChangeFromList(permissions)) {
      await ChangeLeadManagerStore.save(true);
    }
    // ////debugPrint('Сохранённые права доступа: ${prefs.getStringList('permissions')}');
  }

  Future<List<String>> getPermissions() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final permissions = prefs.getStringList('permissions') ?? [];
    // ////debugPrint('Извлечённые права доступа: $permissions');
    return permissions;
  }

  Future<bool> hasPermission(String permission) async {
    final permissions = await getPermissions();
    return permissions.contains(permission);
  }

  Future<List<String>> fetchPermissionsByRoleId() async {
    // Используем _appendQueryParams для добавления organization_id и sales_funnel_id
    final path = await _appendQueryParams('/get-all-permissions');
    if (kDebugMode) {
      //debugPrint('ApiService: fetchPermissionsByRoleId - Generated path: $path');
    }

    try {
      final response = await _getRequest(path);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['permissions'] != null) {
          // Преобразование списка разрешений в List<String>
          return (data['permissions'] as List<dynamic>)
              .map((permission) => permission as String)
              .toList();
        } else {
          throw Exception('Результат отсутствует в ответе');
        }
      } else {
        throw Exception('Ошибка при получении прав доступа!!');
      }
    } catch (e) {
      ////debugPrint('Ошибка при выполнении запроса fetchPermissionsByRoleId: $e');
      rethrow;
    }
  }

  Future<bool> checkUserAccess(int userId) async {
    final response = await _postRequest(
      '/check-access/$userId',
      {'id': userId},
    );

    if (response.statusCode == 200) {
      final decodedJson = json.decode(response.body);
      final result = decodedJson['result'];

      if (result is bool) {
        return result;
      }

      if (result is num) {
        return result != 0;
      }

      if (result is String) {
        final normalized = result.toLowerCase().trim();
        return normalized == 'true' || normalized == '1';
      }
    }

    throw Exception('Не удалось проверить доступ пользователя');
  }

  /// Код уходит на почту пользователя с этим логином.
  /// Ответ всегда одинаковый, есть такой логин или нет.
  Future<void> forgotPin(String login) async {
    final organizationId = await getSelectedOrganization();
    final response = await _postRequest(
      '/forgotPin${organizationId != null ? '?organization_id=$organizationId' : ''}',
      {'login': login.trim()},
    );
    _ensureAuthActionSucceeded(response, fallback: 'forgot_password_error');
  }

  /// Сервер проверяет код из письма. После 200 можно задать новый PIN.
  Future<void> verifyForgotPin({
    required String login,
    required String code,
  }) async {
    final organizationId = await getSelectedOrganization();
    final response = await _postRequest(
      '/forgotPin/verify${organizationId != null ? '?organization_id=$organizationId' : ''}',
      {'login': login.trim(), 'code': code.trim()},
    );
    _ensureAuthActionSucceeded(response, fallback: 'invalid_or_expired_code');
  }

  /// Смена пароля, когда человек помнит текущий.
  /// organization_id и sales_funnel_id уходят и в query, и в теле,
  /// как в `POST /changePassword`.
  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    final organizationId = await getSelectedOrganization();
    final salesFunnelId = await getSelectedSalesFunnel();
    final response = await _postRequest('/changePassword', {
      'current_password': currentPassword,
      'password': password,
      'password_confirmation': passwordConfirmation,
      'organization_id': organizationId ?? '1',
      if (salesFunnelId != null) 'sales_funnel_id': salesFunnelId,
    });
    _ensureAuthActionSucceeded(response, fallback: 'password_change_error');
  }

  /// Письмо с кодом. Ответ всегда 200, есть такая почта или нет.
  Future<void> requestForgotPassword(String email) async {
    final response = await _postRequest('/forgot-password', {
      'email': email.trim(),
    });
    _ensureAuthActionSucceeded(response, fallback: 'forgot_password_error');
  }

  /// Новый пароль по коду из письма. Сервер после этого отзывает
  /// все токены пользователя, см. [endSessionAfterPasswordReset].
  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await _postRequest('/reset-password', {
      'email': email.trim(),
      'code': code.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
    _ensureAuthActionSucceeded(response, fallback: 'password_change_error');
  }

  /// Токен этого устройства сервер уже отозвал.
  /// Возвращает true, если была сессия и приложение ушло на экран входа.
  Future<bool> endSessionAfterPasswordReset() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    await _forceLogoutAndRedirect();
    return true;
  }

  void _ensureAuthActionSucceeded(
    http.Response response, {
    required String fallback,
  }) {
    Object? decoded;
    try {
      decoded = json.decode(response.body);
    } catch (_) {
      decoded = null;
    }
    if (passwordApiSucceeded(response.statusCode, decoded)) return;
    throw authApiException(response.statusCode, decoded, fallback: fallback);
  }
}
