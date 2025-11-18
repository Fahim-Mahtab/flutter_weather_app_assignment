import 'package:flutter/material.dart';
import 'package:weather_app/screens/weather_screen.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather App',
      home:  WeatherApp(),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(),
    );
  }
}
