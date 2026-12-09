import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/api_constants.dart';

class BaseApiService {
  static const Duration _timeout = Duration(seconds: 30);
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('user');
    if (userJson != null) {
      final userData = jsonDecode(userJson);
      return userData['token'] as String?;
    }
    return null;
  }

  Map<String, String> _getHeaders({bool includeAuth = true, String? token}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (includeAuth && token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  void _logRequest(String method, String url, {Map<String, dynamic>? body}) {
    if (kDebugMode) {
      debugPrint('[$method] $url');
      if (body != null) {
        debugPrint('Request body omitted');
      }
    }
  }

  void _logResponse(http.Response response) {
    if (kDebugMode) {
      debugPrint('Response [${response.statusCode}]');
    }
  }

  String? _responseErrorMessage(http.Response response) {
    try {
      final errorData = jsonDecode(response.body);
      if (errorData is! Map<String, dynamic>) return null;

      final message =
          errorData['message'] ?? errorData['detail'] ?? errorData['title'];
      if (message is String && message.isNotEmpty) return message;

      final errors = errorData['errors'];
      if (errors is List && errors.isNotEmpty) {
        return errors.join('\n');
      }
      if (errors is Map<String, dynamic>) {
        final messages = errors.values
            .whereType<List>()
            .expand((messages) => messages)
            .whereType<String>()
            .where((message) => message.isNotEmpty)
            .toList();
        if (messages.isNotEmpty) return messages.join('\n');
      }
    } on FormatException {
      return null;
    }

    return null;
  }

  Future<T> get<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronađen');
    }

    final uri = Uri.parse(
      '${ApiConstants.apiUrl}$endpoint',
    ).replace(queryParameters: queryParameters);

    _logRequest('GET', uri.toString());

    final response = await http
        .get(uri, headers: _getHeaders(token: token))
        .timeout(_timeout);

    _logResponse(response);
    return _handleResponse<T>(response, fromJson);
  }

  Future<List<T>> getAllPages<T>(
    String endpoint, {
    Map<String, String> queryParameters = const {},
    int pageSize = 100,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    if (pageSize < 1 || pageSize > 100) {
      throw ArgumentError.value(pageSize, 'pageSize', 'Must be between 1 and 100');
    }
    final results = <T>[];
    var page = 0;
    while (true) {
      final response = await get<Map<String, dynamic>>(
        endpoint,
        queryParameters: {
          ...queryParameters,
          'page': '$page',
          'pageSize': '$pageSize',
        },
        fromJson: (json) => json,
      );
      final items = response['resultList'] as List<dynamic>;
      final totalCount = response['totalCount'] as int;
      results.addAll(
        items.map((item) => fromJson(item as Map<String, dynamic>)),
      );
      if (results.length >= totalCount) return results;
      if (items.isEmpty) {
        throw StateError('Lista podataka je nepotpuna. Pokušajte ponovo.');
      }
      page++;
    }
  }

  Future<List<T>> getList<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronađen');
    }

    final uri = Uri.parse(
      '${ApiConstants.apiUrl}$endpoint',
    ).replace(queryParameters: queryParameters);

    _logRequest('GET', uri.toString());

    final response = await http
        .get(uri, headers: _getHeaders(token: token))
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode == 200) {
      final responseData = jsonDecode(response.body) as List<dynamic>;
      return responseData
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();
    }

    if (response.statusCode == 401) {
      throw Exception(_responseErrorMessage(response) ?? 'Niste autorizovani');
    }

    if (response.statusCode == 404) {
      throw Exception('Resurs nije pronađen');
    }

    throw Exception('Greška: ${response.statusCode}');
  }

  Future<List<T>> getListAny<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(dynamic) fromJson,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronađen');
    }

    final uri = Uri.parse(
      '${ApiConstants.apiUrl}$endpoint',
    ).replace(queryParameters: queryParameters);

    _logRequest('GET', uri.toString());

    final response = await http
        .get(uri, headers: _getHeaders(token: token))
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode == 200) {
      final responseData = jsonDecode(response.body) as List<dynamic>;
      return responseData.map(fromJson).toList();
    }

    if (response.statusCode == 401) {
      throw Exception('Niste autorizovani');
    }

    if (response.statusCode == 404) {
      throw Exception('Resurs nije pronađen');
    }

    throw Exception('Greška: ${response.statusCode}');
  }

  Future<T> post<T>(
    String endpoint, {
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic>) fromJson,
    bool requiresAuth = true,
  }) async {
    String? token;
    if (requiresAuth) {
      token = await _getToken();
      if (token == null) {
        throw Exception('Token nije pronađen');
      }
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('POST', uri.toString(), body: body);

    final response = await http
        .post(
          uri,
          headers: _getHeaders(includeAuth: requiresAuth, token: token),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    _logResponse(response);
    return _handleResponse<T>(response, fromJson);
  }

  Future<void> postVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
    bool allowUnauthorized = false,
  }) async {
    String? token;
    if (requiresAuth) {
      token = await _getToken();
      if (token == null) {
        throw Exception('Token nije pronađen');
      }
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('POST', uri.toString(), body: body);

    final response = await http
        .post(
          uri,
          headers: _getHeaders(includeAuth: requiresAuth, token: token),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204 ||
        (allowUnauthorized && response.statusCode == 401)) {
      return;
    }

    if (response.statusCode == 401) {
      throw Exception('Niste autorizovani');
    }

    Object? errorData;
    try {
      errorData = jsonDecode(response.body);
    } on FormatException {
      errorData = null;
    }
    if (errorData is Map<String, dynamic>) {
      final message = errorData['message'] ?? errorData['title'];
      if (message is String && message.isNotEmpty) {
        throw Exception(message);
      }

      final errors = errorData['errors'];
      if (errors is List && errors.isNotEmpty) {
        throw Exception(errors.join('\n'));
      }
    }

    throw Exception('Greška: ${response.statusCode}');
  }

  Future<T> put<T>(
    String endpoint, {
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronađen');
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('PUT', uri.toString(), body: body);

    final response = await http
        .put(
          uri,
          headers: _getHeaders(token: token),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    _logResponse(response);
    return _handleResponse<T>(response, fromJson);
  }

  Future<void> putVoid(
    String endpoint, {
    required Map<String, dynamic> body,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronaden');
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('PUT', uri.toString(), body: body);

    final response = await http
        .put(
          uri,
          headers: _getHeaders(token: token),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode == 200 || response.statusCode == 204) return;
    if (response.statusCode == 401) {
      throw Exception('Niste autorizovani');
    }
    throw Exception(
      _responseErrorMessage(response) ?? 'Greška: ${response.statusCode}',
    );
  }

  Future<void> delete(String endpoint) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception('Token nije pronađen');
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('DELETE', uri.toString());

    final response = await http
        .delete(uri, headers: _getHeaders(token: token))
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        _responseErrorMessage(response) ??
            'Brisanje nije uspjelo: ${response.statusCode}',
      );
    }
  }

  Future<void> patchVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
  }) async {
    String? token;
    if (requiresAuth) {
      token = await _getToken();
      if (token == null) {
        throw Exception('Token nije pronađen');
      }
    }

    final uri = Uri.parse('${ApiConstants.apiUrl}$endpoint');
    _logRequest('PATCH', uri.toString(), body: body);

    final response = await http
        .patch(
          uri,
          headers: _getHeaders(includeAuth: requiresAuth, token: token),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    _logResponse(response);

    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return;
    }

    if (response.statusCode == 401) {
      throw Exception('Niste autorizovani');
    }

    if (response.statusCode == 404) {
      throw Exception('Resurs nije pronađen');
    }

    throw Exception('Greška: ${response.statusCode}');
  }

  T _handleResponse<T>(
    http.Response response,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (response.statusCode == 200 || response.statusCode == 201) {
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      return fromJson(responseData);
    } else if (response.statusCode == 401) {
      throw Exception(_responseErrorMessage(response) ?? 'Niste autorizovani');
    } else if (response.statusCode == 404) {
      throw Exception('Resurs nije pronađen');
    } else {
      final errorMessage = _responseErrorMessage(response);
      if (errorMessage != null) throw Exception(errorMessage);
      throw Exception('Greška: ${response.statusCode}');
    }
  }
}
