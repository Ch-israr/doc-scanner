import 'package:flutter/material.dart';

ThemeData buildTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF1F5FD1),
    brightness: brightness,
  ),
);
