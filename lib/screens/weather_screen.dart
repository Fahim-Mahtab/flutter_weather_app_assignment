import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/weather_class.dart';

class WeatherApp extends StatefulWidget {
  const WeatherApp({super.key});

  @override
  State<WeatherApp> createState() => _WeatherAppState();
}

class _WeatherAppState extends State<WeatherApp> {
  final TextEditingController _searchController = TextEditingController(
    text: 'Dhaka',
  );
  bool _loading = false;
  String? _error;
  String? _resolvedCity;
  double? _currentTemp;
  int? _currentCode;
  final List<Hourly> _hourly = [];
  final List<Daily> _daily = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _search());
  }

  Future<void> _search() async {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _hourly.clear();
      _daily.clear();
      _currentTemp = null;
      _currentCode = null;
      _resolvedCity = null;
    });

    try {

      final geoUrl = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeQueryComponent(q)}&count=1&language=en&format=json',
      );
      final geoResp = await http.get(geoUrl);
      if (geoResp.statusCode != 200) throw Exception('Geocoding failed');

      final geoJson = json.decode(geoResp.body) as Map<String, dynamic>;
      final results = (geoJson['results'] as List<dynamic>?) ?? [];
      if (results.isEmpty) throw Exception('Location not found');

      final first = results.first as Map<String, dynamic>;
      final name = '${first['name']}, ${first['country']}';
      final lat = (first['latitude'] as num).toDouble();
      final lon = (first['longitude'] as num).toDouble();

      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon'
        '&current=temperature_2m,weather_code,wind_speed_10m'
        '&hourly=temperature_2m,weather_code'
        '&daily=temperature_2m_max,temperature_2m_min'
        '&forecast_days=10'
        '&timezone=Asia%2FDhaka',
      );
      final resp = await http.get(url);
      if (resp.statusCode != 200) throw Exception('Forecast fetch failed');

      final Map<String, dynamic> jsonData =
          json.decode(resp.body) as Map<String, dynamic>;

      final current =
          (jsonData['current'] as Map<String, dynamic>?) ??
          (jsonData['current_weather'] as Map<String, dynamic>?);
      if (current != null) {
        _currentTemp =
            (current['temperature_2m'] ?? current['temperature']) is num
            ? (current['temperature_2m'] ?? current['temperature']).toDouble()
            : null;
        _currentCode =
            (current['weather_code'] ?? current['weather code']) is num
            ? ((current['weather_code'] ?? current['weather code']) as num)
                  .toInt()
            : null;
      }

      // Hourly
      final hourly = jsonData['hourly'] as Map<String, dynamic>?;
      if (hourly != null) {
        final times = (hourly['time'] as List<dynamic>?)?.cast<String>() ?? [];
        final temps = (hourly['temperature_2m'] as List<dynamic>?) ?? [];
        final codes = (hourly['weather_code'] as List<dynamic>?) ?? [];
        final count = times.length;
        for (var i = 0; i < count; i++) {
          final dt = DateTime.tryParse(times[i]);
          if (dt == null) continue;
          final temp = (i < temps.length && temps[i] is num)
              ? (temps[i] as num).toDouble()
              : 0.0;
          final code = (i < codes.length && codes[i] is num)
              ? (codes[i] as num).toInt()
              : 0;
          _hourly.add(Hourly(time: dt, temperature: temp, weatherCode: code));
          if (_hourly.length >= 24) break;
        }
      }

      ///DAily
      final daily = jsonData['daily'] as Map<String, dynamic>?;
      if (daily != null) {
        final times = (daily['time'] as List<dynamic>?)?.cast<String>() ?? [];
        final maxes = (daily['temperature_2m_max'] as List<dynamic>?) ?? [];
        final mins = (daily['temperature_2m_min'] as List<dynamic>?) ?? [];
        for (var i = 0; i < times.length; i++) {
          final dt = DateTime.tryParse(times[i]);
          final max = (i < maxes.length && maxes[i] is num)
              ? (maxes[i] as num).toDouble()
              : null;
          final min = (i < mins.length && mins[i] is num)
              ? (mins[i] as num).toDouble()
              : null;
          _daily.add(Daily(date: dt, tMax: max, tMin: min));
        }
      }

      setState(() {
        _resolvedCity = name;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  String _formatHour(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);

    if (target == today) return "Today";

    const days = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    return days[target.weekday % 7];
  }

  String _codeText(int? code) {
    if (code == null) return '-';
    if (code == 0) return 'Clear';
    if (code <= 3) return 'Cloudy';
    if (code >= 61 && code <= 82) return 'Rain';
    if (code >= 71 && code <= 86) return 'Snow';
    if (code >= 95) return 'Thunder';
    return 'Unknown';
  }

  IconData _codeIcon(int? code) {
    if (code == null) return Icons.help_outline;
    if (code == 0) return Icons.wb_sunny;
    if (code <= 3) return Icons.cloud;
    if (code >= 61 && code <= 82) return Icons.umbrella;
    if (code >= 71 && code <= 86) return Icons.ac_unit;
    if (code >= 95) return Icons.flash_on;
    return Icons.help_outline;
  }

  IconData _dailyIconForTemp(double? maxTemp) {
    if (maxTemp == null) return Icons.help_outline;
    if (maxTemp >= 30) return Icons.wb_sunny;
    if (maxTemp >= 24) return Icons.wb_cloudy;
    if (maxTemp >= 18) return Icons.cloud;
    return Icons.ac_unit;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF89CFF0), Color(0xFFB0E0E6), Color(0xFFE0F7FA)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          labelText: 'City (e.g. Dhaka)',
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onSubmitted: (_) => _search(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withOpacity(0.7),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _loading ? null : _search,
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Go'),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                if (_resolvedCity != null)
                  Column(
                    children: [
                      const Text(
                        "MY LOCATION",
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _resolvedCity!,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 12),

                Card(
                  elevation: 0,
                  color: Colors.white.withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          _currentTemp != null
                              ? '${_currentTemp!.toStringAsFixed(0)}°'
                              : '--',
                          style: const TextStyle(
                            fontSize: 60,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _codeText(_currentCode),
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Now - Hourly",
                    style: TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                ),
                const SizedBox(height: 8),

                SizedBox(
                  height: 120,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _hourly.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final h = _hourly[i];
                      return Container(
                        width: 90,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _formatHour(h.time),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Icon(
                              _codeIcon(h.weatherCode),
                              color: Colors.black87,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${h.temperature.toStringAsFixed(0)}°',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "10-Day Forecast",
                    style: TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                ),
                const SizedBox(height: 8),

                Expanded(
                  child: ListView.separated(
                    itemCount: _daily.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final d = _daily[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            // Day label
                            Expanded(
                              child: Text(
                                _formatDate(d.date),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.4),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _dailyIconForTemp(d.tMax),
                                size: 18,
                                color: Colors.black87,
                              ),
                            ),

                            const SizedBox(width: 12),

                            Text(
                              'H ${d.tMax?.toStringAsFixed(0) ?? '-'}°',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'L ${d.tMin?.toStringAsFixed(0) ?? '-'}°',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
