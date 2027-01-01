import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, [this.statusCode = 0]);

  @override
  String toString() => message;
}

class ApiService {
  static const String defaultBaseUrl = 'https://baatcheet-backend-zdpy.onrender.com';

  String baseUrl;
  String? token;

  ApiService({this.baseUrl = defaultBaseUrl, this.token});

  String get normalizedBaseUrl => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async {
    final uri = Uri.parse('$normalizedBaseUrl$path').replace(queryParameters: query);
    final res = await http.get(uri, headers: _headers()).timeout(const Duration(seconds: 60));
    return _decode(res);
  }

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$normalizedBaseUrl$path');
    final res = await http
        .post(uri, headers: _headers(), body: body != null ? jsonEncode(body) : null)
        .timeout(const Duration(seconds: 60));
    return _decode(res);
  }

  Future<Map<String, dynamic>> patch(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$normalizedBaseUrl$path');
    final res = await http
        .patch(uri, headers: _headers(), body: body != null ? jsonEncode(body) : null)
        .timeout(const Duration(seconds: 60));
    return _decode(res);
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final uri = Uri.parse('$normalizedBaseUrl$path');
    final res = await http.delete(uri, headers: _headers()).timeout(const Duration(seconds: 60));
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Server response invalid (${res.statusCode})', res.statusCode);
    }
    if (res.statusCode >= 400) {
      throw ApiException((data['error'] ?? 'Request failed').toString(), res.statusCode);
    }
    return data;
  }
}
