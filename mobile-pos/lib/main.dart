import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'about_page.dart';
import 'login_page.dart';
import 'offline_store.dart';
import 'pos_page.dart';
import 'brand_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await OfflineStore.refreshUnreadChangelog(kLatestChangelogVersion);
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "deo'ku",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: kBrandBlue),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBrandBlue,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kBrandBlue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kBrandBlue,
            side: const BorderSide(color: kBrandBlue),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        useMaterial3: true,
      ),
      home: const _StartupGate(),
    );
  }
}

/// Cek sesi login tersimpan lebih dulu — kalau ada, langsung masuk ke POS
/// tanpa perlu login ulang (supaya app tetap bisa dipakai saat offline).
class _StartupGate extends StatelessWidget {
  const _StartupGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: OfflineStore.getSession(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final session = snapshot.data;
        if (session != null) {
          return PosHomePage(
            apiToken: session.apiToken,
            kasirName: session.kasirName,
          );
        }

        return const LoginPage();
      },
    );
  }
}
