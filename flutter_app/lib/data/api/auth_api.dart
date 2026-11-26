import '../../core/api/api_client.dart';
import '../models/json.dart';
import '../models/user.dart';

class OtpSent {
  const OtpSent({this.mobileNumber, this.otpExpiresAt, this.resendAvailableAt, this.message});

  final String? mobileNumber;
  final DateTime? otpExpiresAt;
  final DateTime? resendAvailableAt;
  final String? message;

  factory OtpSent.fromJson(dynamic value) {
    final json = asJson(value);
    return OtpSent(
      mobileNumber: optString(json, 'mobileNumber'),
      otpExpiresAt: optDate(json, 'otpExpiresAt'),
      resendAvailableAt: optDate(json, 'resendAvailableAt'),
      message: optString(json, 'message'),
    );
  }
}

/// Authentication and own-profile endpoints (/api/v1/auth, /api/v1/profile).
class AuthApi {
  AuthApi(this._api);

  final ApiClient _api;

  static User _user(dynamic data) => User.fromJson(asJson(data)['user']);

  Future<OtpSent> register({
    required String fullName,
    required String mobileNumber,
    required String password,
    required String confirmPassword,
  }) =>
      _api.post('/api/v1/auth/register', OtpSent.fromJson, {
        'fullName': fullName,
        'mobileNumber': mobileNumber,
        'password': password,
        'confirmPassword': confirmPassword,
      });

  Future<void> verifyOtp(String mobileNumber, String code) =>
      _api.post('/api/v1/auth/otp/verify', (_) {}, {'mobileNumber': mobileNumber, 'code': code});

  Future<OtpSent> resendOtp(String mobileNumber) =>
      _api.post('/api/v1/auth/otp/resend', OtpSent.fromJson, {'mobileNumber': mobileNumber});

  Future<User> login(String mobileNumber, String password) =>
      _api.post('/api/v1/auth/login', _user, {'mobileNumber': mobileNumber, 'password': password});

  Future<void> logout() => _api.post('/api/v1/auth/logout', (_) {});

  Future<User> me() => _api.get('/api/v1/auth/me', _user);

  Future<User> updateProfile(String fullName) => _api.patch('/api/v1/profile', _user, {'fullName': fullName});

  Future<User> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) =>
      _api.post('/api/v1/profile/password', _user, {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmNewPassword': confirmNewPassword,
      });
}
