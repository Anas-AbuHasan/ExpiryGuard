import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app.dart';
const _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://yxtlcsxqeohkwvzlsxwc.supabase.co',
);
const _supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_iXWTydtHzgBmHWgzlKlbsw_kx1u8RWz',
);

Future<void> main() => runExpiryGuard();

Future<void> runExpiryGuard() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones(); // needed for the Asia/Hebron business date
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      persistSession: true,
      autoRefreshToken: true,
    ),
  );
  runApp(const ExpiryGuardApp());
}
