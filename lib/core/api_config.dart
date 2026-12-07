import 'package:flutter/foundation.dart';

abstract final class ApiConfig {
  static String get baseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://localhost:8000/api/v1';
  }

  static String resolveImageUrl(String path) {
    final uri = Uri.tryParse(path);
    if (uri != null && uri.hasScheme) return path;
    final origin = Uri.parse(baseUrl)
        .replace(path: '', query: null, fragment: null);
    return origin.resolve(path).toString();
  }
}
