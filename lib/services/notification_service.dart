import 'dart:math';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Note: flutter_local_notifications is platform-only (Android/iOS).
/// Make sure you add flutter_local_notifications to pubspec.yaml if you
/// want local notifications. For web this service will only store prefs
/// and return tips (no native notifications).
///
/// This file provides no-op behavior on web; real notifications require
/// flutter_local_notifications setup (channel & AndroidManifest changes).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  Timer? _ticker;
  final Random _rnd = Random();

  final List<String> _professionalTips = [
    'Use low-poly meshes to speed up real-time previews.',
    'Group meshes logically for easier transformations.',
    'Export models using consistent scale to avoid import issues.',
  ];

  final List<String> _friendlyTips = [
    'Tip: You can import .obj files from Settings → Import.',
    'Did you know? Use the Gallery to store your projects.',
    'Shortcuts make you faster — add them as you implement the editor!',
  ];

  Future<void> initialize() async {
    // On mobile we would initialize flutter_local_notifications here.
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('tips_enabled') ?? false;
    if (enabled) scheduleRandomTips();
  }

  String randomTip({bool professional = false}) {
    final list = professional ? _professionalTips : _friendlyTips;
    return list[_rnd.nextInt(list.length)];
  }

  Future<void> showTipNow(String tip) async {
    if (kIsWeb) {
      // no local notification support here; you might show an in-app dialog instead
      return;
    }
    // On mobile you'd show a local notification (requires flutter_local_notifications)
    // This implementation intentionally leaves the platform-specific init to you.
  }

  Future<void> scheduleRandomTips() async {
    await cancelScheduledTips();
    // For simplicity, schedule an in-process timer (only while app runs)
    _ticker = Timer.periodic(const Duration(hours: 6), (_) async {
      final prefs = await SharedPreferences.getInstance();
      final prof = prefs.getBool('professional_mode') ?? false;
      final tip = randomTip(professional: prof);
      await showTipNow(tip);
    });
  }

  Future<void> cancelScheduledTips() async {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> setTipsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tips_enabled', enabled);
    if (enabled) scheduleRandomTips();
    else cancelScheduledTips();
  }

  Future<bool> getTipsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('tips_enabled') ?? false;
  }

  Future<void> setProfessionalMode(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('professional_mode', v);
  }

  Future<bool> getProfessionalMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('professional_mode') ?? false;
  }
}