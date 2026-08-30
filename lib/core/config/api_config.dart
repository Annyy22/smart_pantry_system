class ApiConfig {
  ApiConfig._();

  // Supply at run/build time with:
  // --dart-define=OPENWEATHER_API_KEY=your_key
  static const openWeatherApiKey = String.fromEnvironment(
    'OPENWEATHER_API_KEY',
    defaultValue: '764ca4c349dffdf3511b006858605b83',
  );

  static const geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: 'AQ.Ab8RN6ISnYba20vfBXFj7EUy-bUyD2eZ1XfI1p_peYFWJH4AlA',
  );

  static const weatherLatitude = 3.1390;
  static const weatherLongitude = 101.6869;
  static const weatherLocationName = 'Kuala Lumpur';
}
