class Hourly {
  final DateTime time;
  final double temperature;
  final int weatherCode;
  Hourly({
    required this.time,
    required this.temperature,
    required this.weatherCode,
  });
}

class Daily {
  final DateTime? date;
  final double? tMax;
  final double? tMin;
  Daily({this.date, this.tMax, this.tMin});
}
