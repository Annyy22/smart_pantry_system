class ApiConfig {
  ApiConfig._();

  // Supply at run/build time with:
  // --dart-define=OPENWEATHER_API_KEY=your_key
  static const openWeatherApiKey = String.fromEnvironment(
    'OPENWEATHER_API_KEY',
  );

  static const weatherLatitude = 3.1390;
  static const weatherLongitude = 101.6869;
  static const weatherLocationName = 'Kuala Lumpur';
}
