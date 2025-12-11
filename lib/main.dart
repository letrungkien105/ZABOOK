// lib/main.dart

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zalo_app/auth_gate.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00BFA6);
    const slateGrayBackground = Color(0xFF1A202C);
    const darkGraySurface = Color(0xFF2D3748);
    final textTheme = Theme.of(context).textTheme;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ZABOOK', // Đổi tên hiển thị trong trình đa nhiệm
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: slateGrayBackground,
        textTheme: GoogleFonts.poppinsTextTheme(textTheme).apply(bodyColor: Colors.white, displayColor: Colors.white),
        
        colorScheme: const ColorScheme.dark(
          primary: primaryColor,
          background: slateGrayBackground,
          surface: darkGraySurface,
        ),

        // --- GIAO DIỆN HIỆN ĐẠI HƠN ---

        // 1. Ô nhập liệu bo tròn hơn
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: darkGraySurface.withOpacity(0.8),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: const BorderSide(color: primaryColor, width: 1.5),
          ),
        ),

        // 2. Nút bấm dạng "viên thuốc"
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(), // Bo tròn tối đa
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),

        // 3. Card bo tròn mềm mại
        cardTheme: CardThemeData(
          elevation: 0,
          color: darkGraySurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
        ),

        // 4. Thanh điều hướng dưới cùng
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: darkGraySurface.withOpacity(0.95),
          elevation: 0,
          indicatorColor: primaryColor.withOpacity(0.8),
          labelTextStyle: MaterialStateProperty.all(GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500)),
        ),
        
        // 5. AppBar với đường kẻ phân cách tinh tế
        appBarTheme: AppBarTheme(
          backgroundColor: slateGrayBackground,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
          shape: Border(bottom: BorderSide(color: darkGraySurface, width: 1.5)),
        ),
      ),
      home: const AuthGate(),
    );
  }
}
