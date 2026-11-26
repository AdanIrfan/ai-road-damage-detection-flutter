/// An error response from the main backend, or a network failure (status 0).
///
/// The backend always answers `{ success: false, error: { code, message, details? } }`; the
/// message is already safe to show to people.
class ApiError implements Exception {
  ApiError(this.status, this.code, this.message, [this.details]);

  final int status;
  final String code;
  final String message;
  final Map<String, dynamic>? details;

  static const networkCode = 'NETWORK_ERROR';

  bool get isNetwork => code == networkCode;

  /// Per-field validation messages (`details.fields`), if the server sent any.
  Map<String, List<String>> get fieldErrors {
    final fields = details?['fields'];
    if (fields is! Map) return const {};
    final result = <String, List<String>>{};
    fields.forEach((key, value) {
      if (value is List) result['$key'] = value.map((e) => '$e').toList();
    });
    return result;
  }

  /// First message for one field, or null.
  String? fieldError(String field) {
    final list = fieldErrors[field];
    return list == null || list.isEmpty ? null : list.first;
  }

  @override
  String toString() => 'ApiError($status, $code): $message';
}

/// A friendly message for any thrown value.
String errorMessage(Object? error) =>
    error is ApiError ? error.message : 'Something went wrong. Please try again.';
