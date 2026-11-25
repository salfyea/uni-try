class ApiException implements Exception {
  const ApiException(this.message, {this.status});

  final String message;
  final int? status;

  @override
  String toString() => 'ApiException($status): $message';
}

const genericError = 'Server bermasalah, coba lagi sebentar.';

/// Pesan untuk user dari error apa pun; error tak terduga tidak boleh membekukan layar.
String errorMessage(Object error) =>
    error is ApiException ? error.message : genericError;
