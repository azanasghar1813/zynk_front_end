import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserState {
  // Username shown across the UI
  static final ValueNotifier<String> username = ValueNotifier<String>('Guest');

  // Avatar stored as base64 string (nullable)
  static final ValueNotifier<String?> avatarBase64 = ValueNotifier<String?>(null);

  // Full name (nullable)
  static final ValueNotifier<String?> fullName = ValueNotifier<String?>(null);

  // Initialize from Supabase current user / profiles table or from local cache
  static Future<void> init() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      username.value = 'Guest';
      avatarBase64.value = null;
      fullName.value = null;
      return;
    }

    // Try loading cached avatar from SharedPreferences first (fast)
    try {
      final sp = await SharedPreferences.getInstance();
      final cached = sp.getString('profile_image_data');
      if (cached != null && cached.isNotEmpty) {
        avatarBase64.value = cached;
      }
    } catch (_) {}

    try {
      final resp = await client.from('profiles').select('username,full_name,avatar_base64').eq('id', user.id).maybeSingle();
      if (resp != null && resp is Map) {
        if (resp['username'] != null && resp['username'] is String && (resp['username'] as String).isNotEmpty) {
          username.value = resp['username'] as String;
        } else {
          // fallback to metadata or email
          final meta = user.userMetadata;
          final metaName = meta != null ? (meta['username'] ?? meta['full_name']) : null;
          username.value = (metaName is String && metaName.isNotEmpty) ? metaName : (user.email ?? 'Guest');
        }

        if (resp['full_name'] != null && resp['full_name'] is String && (resp['full_name'] as String).isNotEmpty) {
          fullName.value = resp['full_name'] as String;
        }

        final serverAvatar = resp['avatar_base64'] as String?;
        if (serverAvatar != null && serverAvatar.isNotEmpty) {
          avatarBase64.value = serverAvatar;
          // cache locally
          try {
            final sp = await SharedPreferences.getInstance();
            await sp.setString('profile_image_data', serverAvatar);
          } catch (_) {}
        }
        return;
      }
    } catch (_) {
      // ignore errors, fallback to metadata
    }

    // Fallback to user metadata or email if profiles row missing
    final metaName = user.userMetadata?['username'] ?? user.userMetadata?['full_name'];
    if (metaName != null && metaName is String && metaName.isNotEmpty) {
      username.value = metaName;
    } else {
      username.value = user.email ?? 'Guest';
    }
  }
}