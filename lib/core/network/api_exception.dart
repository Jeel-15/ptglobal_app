enum ApiErrorKind {
  network,
  timeout,
  unauthenticated,
  forbidden,
  validation,
  throttled,
  notFound,
  conflict,
  server,
  unknown,
}

/// Single error type the UI ever sees from the data layer.
class ApiException implements Exception {
  ApiException({
    required this.kind,
    required this.message,
    this.status,
    this.code,
    this.errors = const {},
    this.data = const {},
  });

  final ApiErrorKind kind;
  final String message;
  final int? status;

  /// Backend machine code, e.g. `otp_required`, `inactive`, `throttle`.
  final String? code;

  /// Laravel validation map: field -> messages.
  final Map<String, List<String>> errors;
  final Map<String, dynamic> data;

  bool get isOffline =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  String? firstError(String field) {
    final l = errors[field];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  /// Friendly line for banners/toasts.
  String get friendly => switch (kind) {
    ApiErrorKind.network =>
      "Can't reach the server. Check your internet connection.",
    ApiErrorKind.timeout => 'The server is taking too long. Please try again.',
    ApiErrorKind.server => 'Something went wrong on our side. Try again soon.',
    _ => message,
  };

  @override
  String toString() => 'ApiException($kind, $status, $code, $message)';
}
