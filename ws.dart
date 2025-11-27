import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WeatherService {
  final String _apiKey;
  final String _baseUrl;
  final Duration _requestTimeout = const Duration(seconds: 12);
  final int _retryLimit = 3;

  WeatherService()
      : _apiKey = const String.fromEnvironment('API_KEY'),
        _baseUrl = const String.fromEnvironment('BASE_URL') {
    if (_apiKey.isEmpty || _baseUrl.isEmpty) {
      throw Exception('API_KEY or BASE_URL is not defined! Provide them via --dart-define.');
    }
  }

  /// Construct weather icon URL
  String getIconUrl(String code) => 'https://cdn.weatherbit.io/static/img/icons/$code.png';

  /// Retry mechanism for HTTP requests
  Future<http.Response> _attemptRequest(Future<http.Response> Function() request) async {
    int tries = 0;
    while (true) {
      try {
        tries++;
        return await request().timeout(_requestTimeout);
      } catch (e) {
        if (tries >= _retryLimit) rethrow;
        await Future.delayed(Duration(milliseconds: 500 * tries));
      }
    }
  }

  /// Store data in local cache
  Future<void> _saveToCache(String key, Map<String, dynamic> value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(value));
    } catch (_) {}
  }

  /// Retrieve cached data
  Future<Map<String, dynamic>?> _readFromCache(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(key);
      if (jsonString == null) return null;
      return jsonDecode(jsonString);
    } catch (_) {
      return null;
    }
  }

  /// Get current weather by city
  Future<Map<String, dynamic>> getCurrentWeather(String city) async {
    final uri = Uri.parse('$_baseUrl/current?city=$city&units=metric&key=$_apiKey');

    try {
      final response = await _attemptRequest(() => http.get(uri));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;

        if (data['data'] == null || (data['data'] as List).isEmpty) {
          throw Exception('City not found');
        }

        final rawWeather = (data['data'] as List).first as Map<String, dynamic>;
        final formatted = _formatCurrentWeather(rawWeather);

        await _saveToCache('cache_current_$city', formatted);
        return formatted;
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      final cached = await _readFromCache('cache_current_$city');
      if (cached != null) return cached;
      rethrow;
    }
  }

  /// Provide detailed weather description
  String _getDetailedDescription(String desc) {
    final lowerDesc = desc.toLowerCase();

    if (lowerDesc.contains('clear')) {
      return 'Clear skies with bright sunshine. A great day ahead!';
    } else if (lowerDesc.contains('cloud')) {
      return 'Cloudy conditions with limited sunlight.';
    } else if (lowerDesc.contains('rain')) {
      return 'Rain showers expected. Carry an umbrella.';
    } else if (lowerDesc.contains('snow')) {
      return 'Snowfall is expected, making roads slippery.';
    } else if (lowerDesc.contains('storm')) {
      return 'Stormy conditions with strong winds. Stay indoors.';
    } else if (lowerDesc.contains('fog')) {
      return 'Foggy weather with low visibility. Drive carefully.';
    } else if (lowerDesc.contains('mist')) {
      return 'Light mist reducing visibility slightly.';
    }

    return 'Current weather: $desc';
  }

  Map<String, dynamic> _formatCurrentWeather(Map<String, dynamic> data) {
    return {
      'name': data['city_name'] ?? 'Unknown',
      'coord': {'lat': data['lat'], 'lon': data['lon']},
      'sys': {'country': data['country_code'] ?? ''},
      'main': {
        'temp': data['temp'] ?? 0,
        'feels_like': data['app_temp'] ?? 0,
        'humidity': data['rh'] ?? 0,
        'pressure': data['pres'] ?? 0,
      },
      'wind': {'speed': data['wind_spd'] ?? 0},
      'clouds': {'all': data['clouds'] ?? 0},
      'weather': [
        {
          'description': _getDetailedDescription(data['weather']?['description'] ?? ''),
          'icon': data['weather']?['icon'] ?? ''
        }
      ],
    };
  }

  /// Fetch 3-day forecast using coordinates
  Future<Map<String, dynamic>> getForecast(double lat, double lon) async {
    final uri = Uri.parse('$_baseUrl/forecast/daily?lat=$lat&lon=$lon&days=3&units=metric&key=$_apiKey');

    try {
      final response = await _attemptRequest(() => http.get(uri));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final forecast = _formatForecast(data);

        await _saveToCache('cache_forecast_${lat}_$lon', forecast);
        return forecast;
      } else {
        throw Exception('Error ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      final cached = await _readFromCache('cache_forecast_${lat}_$lon');
      if (cached != null) return cached;
      rethrow;
    }
  }

  Map<String, dynamic> _formatForecast(Map<String, dynamic> data) {
    final forecastData = (data['data'] as List).take(3).toList();

    final dailyForecasts = forecastData.map((item) {
      return {
        'dt': item['ts'] ?? 0,
        'temp': {'min': item['min_temp'] ?? 0, 'max': item['max_temp'] ?? 0},
        'weather': [
          {
            'description': _getDetailedDescription(item['weather']?['description'] ?? ''),
            'icon': item['weather']?['icon'] ?? ''
          }
        ],
      };
    }).toList();

    return {'daily': dailyForecasts};
  }
}
