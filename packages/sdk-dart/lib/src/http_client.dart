/// Thin HTTP client with automatic retry logic.
library;

import 'dart:convert';
import 'package:http/http.dart' as http;

/// Wraps [http.Client] with exponential-back-off retries.
class CubeageHttpClient {
  final http.Client _client;
  final String baseUrl;

  /// Delays between successive retry attempts.
  static const _retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  CubeageHttpClient({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  /// Performs a POST request to [path] with [body] as JSON.
  ///
  /// Retries up to [maxRetries] times on network errors or 5xx responses.
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    int maxRetries = 3,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final encoded = jsonEncode(body);
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    Exception? lastError;
    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final response = await _client.post(uri, headers: headers, body: encoded);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return jsonDecode(response.body) as Map<String, dynamic>;
        }
        if (response.statusCode < 500) {
          // 4xx — don't retry client errors.
          throw HttpException(
            'HTTP ${response.statusCode}: ${response.body}',
            statusCode: response.statusCode,
          );
        }
        lastError = HttpException(
          'HTTP ${response.statusCode}: ${response.body}',
          statusCode: response.statusCode,
        );
      } on HttpException {
        rethrow;
      } catch (e) {
        lastError = Exception('Network error: $e');
      }

      if (attempt < maxRetries) {
        await Future.delayed(_retryDelays[attempt < _retryDelays.length
            ? attempt
            : _retryDelays.length - 1]);
      }
    }
    throw lastError!;
  }

  /// Performs a GET request to [path] with [queryParams].
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParams,
    int maxRetries = 3,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: queryParams);
    final headers = {'Accept': 'application/json'};

    Exception? lastError;
    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final response = await _client.get(uri, headers: headers);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return jsonDecode(response.body) as Map<String, dynamic>;
        }
        if (response.statusCode < 500) {
          throw HttpException(
            'HTTP ${response.statusCode}: ${response.body}',
            statusCode: response.statusCode,
          );
        }
        lastError = HttpException(
          'HTTP ${response.statusCode}: ${response.body}',
          statusCode: response.statusCode,
        );
      } on HttpException {
        rethrow;
      } catch (e) {
        lastError = Exception('Network error: $e');
      }

      if (attempt < maxRetries) {
        await Future.delayed(_retryDelays[attempt < _retryDelays.length
            ? attempt
            : _retryDelays.length - 1]);
      }
    }
    throw lastError!;
  }

  /// Closes the underlying HTTP client.
  void close() => _client.close();
}

/// Thrown when the server returns a non-2xx response.
class HttpException implements Exception {
  final String message;
  final int statusCode;

  const HttpException(this.message, {required this.statusCode});

  @override
  String toString() => 'HttpException($statusCode): $message';
}
