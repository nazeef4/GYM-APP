import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'app/app.dart';
import 'core/env.dart';
import 'data/remote/api_client.dart';
import 'data/repositories/subscription_repository.dart';
import 'data/supabase/supabase_service.dart';

final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Env.assertConfigured();

  // ---- Supabase (auth + RLS-scoped data plane) ----
  await SupabaseService.initialize();

  // ---- Firebase (Crashlytics + FCM) — fail-soft so the app runs without
  // google-services files during local development ----
  try {
    await Firebase.initializeApp();
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (_) {
    // Firebase not configured in this environment — analytics disabled
  }

  // ---- Local notifications (workout reminders) ----
  await flutterLocalNotificationsPlugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  // ---- RevenueCat (store purchases; entitlements still server-verified) ----
  final apiKey = Platform.isIOS
      ? Env.revenueCatApiKeyIos
      : Env.revenueCatApiKeyAndroid;
  if (apiKey.isNotEmpty) {
    await SubscriptionRepository(
      api: ApiClient(),
    ).configure(apiKey);
  }

  runApp(const ProviderScope(child: FlexAnatomyApp()));
}
