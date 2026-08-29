import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../models/models.dart';

class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  bool get isConfigured => ApiConfig.openWeatherApiKey.isNotEmpty;

  Future<WeatherSnapshot?> fetchCurrentWeather() async {
    if (!isConfigured) return null;

    final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '${ApiConfig.weatherLatitude}',
      'lon': '${ApiConfig.weatherLongitude}',
      'units': 'metric',
      'appid': ApiConfig.openWeatherApiKey,
    });
    final response = await _client.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Weather information is temporarily unavailable.');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final main = data['main'] as Map<String, dynamic>? ?? const {};
    final weather = data['weather'] as List<dynamic>? ?? const [];
    final first = weather.isEmpty
        ? const <String, dynamic>{}
        : weather.first as Map<String, dynamic>;

    return WeatherSnapshot(
      locationName: (data['name'] as String?) ?? ApiConfig.weatherLocationName,
      temperatureC: (main['temp'] as num?)?.toDouble() ?? 0,
      humidityPercent: (main['humidity'] as num?)?.toDouble() ?? 0,
      condition:
          ((first['main'] ?? first['description'] ?? 'unknown') as String)
              .toLowerCase(),
      recordedAt: DateTime.now().toUtc(),
    );
  }
}
