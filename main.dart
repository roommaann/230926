import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'weather_service.dart';
import 'dart:math' as math;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final service = WeatherService();
    runApp(WeatherApp(service: service));
  } catch (e) {
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text('Configuration error: ${e.toString()}'),
        ),
      ),
    ));
  }
}

class WeatherApp extends StatelessWidget {
  final WeatherService service;
  const WeatherApp({required this.service, super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather',
      debugShowCheckedModeBanner: false,
      showSemanticsDebugger: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212), 
    primary: const Color(0xFF1E88E5),  
    secondary: const Color(0xFFD81B60), 
    surface: const Color(0xFF1C1C1C),  
    background: const Color(0xFF121212), 
  ),
)
        
        cardTheme: CardThemeData(
          color: const Color(0xFF1A1F3A).withOpacity(0.6),
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      home: HomeScreen(service: service),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final WeatherService service;
  const HomeScreen({required this.service, super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _current;
  Map<String, dynamic>? _forecast;
  static const lastCityKey = 'last_city';
  late AnimationController _starController;
  late AnimationController _cloudController;

  @override
  void initState() {
    super.initState();
    _starController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    
    _cloudController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
    
    _loadLastCity();
  }

  @override
  void dispose() {
    _starController.dispose();
    _cloudController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadLastCity() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getString(lastCityKey);
      if (last != null && last.isNotEmpty) {
        _controller.text = last;
        _searchWeather(last);
      }
    } catch (e) {
      print('Error : $e');
    }
  }

  Future<void> _saveLastCity(String city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(lastCityKey, city);
    } catch (e) {
      print('Error saving city: $e');
    }
  }

  Future<void> _searchWeather(String city) async {
    if (city.trim().isEmpty) {
      setState(() => _error = 'Please enter a city name');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final current = await widget.service.fetchCurrentWeather(city);
      final coord = current['coord'] as Map<String, dynamic>? ?? {};
      final lat = (coord['lat'] as num?)?.toDouble();
      final lon = (coord['lon'] as num?)?.toDouble();

      if (lat == null || lon == null) {
        throw Exception('Coordinates not found in API response');
      }

      final forecast = await widget.service.fetchForecastByCoords(lat, lon);

      setState(() {
        _current = current;
        _forecast = forecast;
        _error = null;
      });

      await _saveLastCity(city);
    } catch (e) {
      setState(() {
        _current = null;
        _forecast = null;
        _error = 'Error: ${e.toString()}';
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildStarryBackground() {
    return AnimatedBuilder(
      animation: _starController,
      builder: (context, child) {
        return CustomPaint(
          painter: StarryNightPainter(_starController.value),
          child: Container(),
        );
      },
    );
  }

  Widget _buildFloatingClouds() {
    return AnimatedBuilder(
      animation: _cloudController,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned(
              left: -100 + (_cloudController.value * MediaQuery.of(context).size.width * 1.2),
              top: 50,
              child: Opacity(
                opacity: 0.15,
                child: Icon(Icons.cloud, size: 120, color: Colors.white),
              ),
            ),
            Positioned(
              right: -150 + (_cloudController.value * MediaQuery.of(context).size.width * 1.5),
              top: 120,
              child: Opacity(
                opacity: 0.1,
                child: Icon(Icons.cloud, size: 160, color: Colors.white),
              ),
            ),
            Positioned(
              left: 50 + (_cloudController.value * MediaQuery.of(context).size.width * 0.8),
              bottom: 100,
              child: Opacity(
                opacity: 0.12,
                child: Icon(Icons.cloud, size: 100, color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A1F3A).withOpacity(0.8),
            const Color(0xFF2D3561).withOpacity(0.6),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF64B5F6).withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF64B5F6).withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Enter city name (e.g., London, Tokyo)',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                prefixIcon: Icon(Icons.search, color: const Color(0xFF64B5F6)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: const Color(0xFF0F1729).withOpacity(0.8),
              ),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) _searchWeather(v.trim());
              },
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF64B5F6), Color(0xFF2196F3)],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF64B5F6).withOpacity(0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: _loading
                  ? null
                  : () {
                      final text = _controller.text.trim();
                      if (text.isNotEmpty) _searchWeather(text);
                    },
              icon: const Icon(Icons.search, color: Colors.white),
              label: const Text('Search', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentCard() {
    if (_current == null) return const SizedBox.shrink();

    final name = _current!['name'] ?? 'Unknown';
    final country = (_current!['sys'] as Map<String, dynamic>?)?['country'] ?? '';
    final main = _current!['main'] as Map<String, dynamic>? ?? {};
    final temp = (main['temp'] as num?)?.toDouble();
    final feelsLike = (main['feels_like'] as num?)?.toDouble();
    final humidity = main['humidity'];
    final pressure = main['pressure'];
    final wind = (_current!['wind'] as Map<String, dynamic>? ?? {})['speed'];
    final weatherList = _current!['weather'] as List<dynamic>? ?? [];
    final weather = weatherList.isNotEmpty ? (weatherList[0] as Map<String, dynamic>) : null;
    final description = weather?['description'] ?? '';
    final icon = weather?['icon'] ?? '';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF1A237E).withOpacity(0.9),
              const Color(0xFF311B92).withOpacity(0.8),
              const Color(0xFF4A148C).withOpacity(0.7),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF64B5F6).withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF9C27B0).withOpacity(0.3),
              blurRadius: 25,
              spreadRadius: 3,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(28.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on, color: Color(0xFF64B5F6), size: 32),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '$name${country.isNotEmpty ? ", $country" : ""}',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (icon.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFFEB3B).withOpacity(0.3),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Image.network(
                  widget.service.iconUrl(icon),
                  width: 140,
                  height: 140,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.cloud, size: 140, color: Color(0xFF64B5F6)),
                ),
              ),
            const SizedBox(height: 12),
            if (temp != null)
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF64B5F6), Color(0xFF00E5FF)],
                ).createShader(bounds),
                child: Text(
                  '${temp.toStringAsFixed(1)}°C',
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              description.toUpperCase(),
              style: const TextStyle(
                fontSize: 20,
                color: Color(0xFF64B5F6),
                fontWeight: FontWeight.w600,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            if (feelsLike != null)
              Text(
                'Feels like ${feelsLike.toStringAsFixed(1)}°C',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 28),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    const Color(0xFF64B5F6).withOpacity(0.5),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildWeatherDetail(Icons.water_drop, 'Humidity', '${humidity ?? '-'}%', const Color(0xFF00E5FF)),
                _buildWeatherDetail(Icons.air, 'Wind Speed', '${wind ?? '-'} m/s', const Color(0xFF64B5F6)),
                _buildWeatherDetail(Icons.compress, 'Pressure', '${pressure ?? '-'} hPa', const Color(0xFF9C27B0)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeatherDetail(IconData icon, String label, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.4), width: 1),
          ),
          child: Icon(icon, color: color, size: 32),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildForecast() {
    if (_forecast == null) return const SizedBox.shrink();
    final daily = _forecast!['daily'] as List<dynamic>? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF64B5F6), Color(0xFF2196F3)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.calendar_today, size: 24, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Text(
                '3-Day Forecast',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
        ...daily.map((d) {
          final dt = DateTime.fromMillisecondsSinceEpoch((d['dt'] as int) * 1000);
          final temps = d['temp'] as Map<String, dynamic>? ?? {};
          final min = (temps['min'] as num?)?.toDouble();
          final max = (temps['max'] as num?)?.toDouble();
          final weatherList = d['weather'] as List<dynamic>? ?? [];
          final weather = weatherList.isNotEmpty ? (weatherList[0] as Map<String, dynamic>) : null;
          final desc = weather?['description'] ?? '';
          final icon = weather?['icon'] ?? '';

          final dayName = _getDayName(dt.weekday);
          final dateStr = '${dt.day}/${dt.month}/${dt.year}';

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF1A1F3A).withOpacity(0.8),
                  const Color(0xFF2D3561).withOpacity(0.6),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF64B5F6).withOpacity(0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF64B5F6).withOpacity(0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  // Icon
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF64B5F6).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: icon.isNotEmpty
                        ? Image.network(widget.service.iconUrl(icon), width: 50, height: 50)
                        : const Icon(Icons.cloud, size: 50, color: Color(0xFF64B5F6)),
                  ),
                  const SizedBox(width: 16),
                  // Day and Description
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dateStr,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          desc,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF64B5F6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  // Temperature
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${max?.round() ?? '-'}°',
                        style: const TextStyle(
                          color: Color(0xFFFF6B6B),
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${min?.round() ?? '-'}°',
                        style: const TextStyle(
                          color: Color(0xFF4ECDC4),
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ],
    );
  }

  String _getDayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFF64B5F6), Color(0xFF00E5FF)],
          ).createShader(bounds),
          child: const Text(
            'Weather Forecast',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: Colors.white,
            ),
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Gradient Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0A0E27),
                  Color(0xFF1A1F3A),
                  Color(0xFF2D3561),
                  Color(0xFF1A1F3A),
                  Color(0xFF0A0E27),
                ],
              ),
            ),
          ),
          // Starry Background
          _buildStarryBackground(),
          // Floating Clouds
          _buildFloatingClouds(),
          // Main Content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildSearchBar(),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(
                        color: const Color(0xFF64B5F6),
                        strokeWidth: 3,
                      ),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B6B).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFFF6B6B).withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Color(0xFFFF6B6B)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: Color(0xFFFF6B6B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  _buildCurrentCard(),
                  _buildForecast(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Custom Painter for Starry Night Background
class StarryNightPainter extends CustomPainter {
  final double animationValue;

  StarryNightPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    final random = math.Random(42); // Fixed seed for consistent star positions

    for (int i = 0; i < 100; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final opacity = (0.3 + (random.nextDouble() * 0.7 * (0.5 + 0.5 * math.sin(animationValue * 2 * math.pi + i))));
      final size_star = 1.0 + random.nextDouble() * 2;

      paint.color = Colors.white.withOpacity(opacity);
      canvas.drawCircle(Offset(x, y), size_star, paint);
    }
  }

  @override
  bool shouldRepaint(StarryNightPainter oldDelegate) => true;
}