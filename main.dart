import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyBnWEqEVFUxq76BrsdWST5CoGRW-gPLm2Q',
      appId: '1:217879107788:android:c4f42be3abead1f9c2ca69',
      messagingSenderId: '217879107788',
      projectId: 'coupon-winner-bet',
      storageBucket: 'coupon-winner-bet.firebasestorage.app',
    ),
  );
  runApp(const CouponApp());
}

class CouponApp extends StatelessWidget {
  const CouponApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Coupon Winner Bet',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
      ),
      home: const AuthGate(),
    );
  }
}
