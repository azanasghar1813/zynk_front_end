import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'user_state.dart';

class AuthService {
  final SupabaseClient supabase = Supabase.instance.client;
  final String _backend = AppConfig.backendBaseUrl;

  Future<User?> signIn({required String identifier, required String password}) async {
    final isEmail = identifier.contains('@');
    if (isEmail) {
      final res = await supabase.auth.signInWithPassword(email: identifier, password: password);
      return res.user;
    } else {
      final resp = await supabase.from('profiles').select('email').eq('username', identifier).maybeSingle();
      if (resp == null) throw Exception('User not found');
      final email = (resp as Map)['email'] as String;
      final res = await supabase.auth.signInWithPassword(email: email, password: password);
      return res.user;
    }
  }

  Future<void> signInGuest({String displayName = 'Guest'}) async {
    UserState.username.value = displayName;
    return;
  }

  Future<void> signOut() async {
    UserState.username.value = 'Guest';
    await supabase.auth.signOut();
  }

  Future<http.Response> sendSignupOtp({required String username, required String email, required String password}) async {
    final url = Uri.parse('$_backend/signup');
    final body = {'username': username, 'email': email, 'password': password};
    return await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
  }

  Future<http.Response> verifyOtp({required String email, required String otp}) async {
    final url = Uri.parse('$_backend/verify');
    final body = {'email': email, 'otp': otp};
    return await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
  }

  Future<void> resetPassword(String email) async {
    await supabase.auth.resetPasswordForEmail(email);
  }

  // Upsert profile fields (username, full_name, avatar_base64).
  Future<Map<String, dynamic>?> upsertProfile({
    String? username,
    String? fullName,
    String? avatarBase64,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) throw Exception('Not signed in');

    final payload = {
      'id': user.id,
      if (username != null) 'username': username,
      if (fullName != null) 'full_name': fullName,
      if (avatarBase64 != null) 'avatar_base64': avatarBase64,
      'email': user.email,
    };

    final res = await supabase.from('profiles').upsert(payload).select().maybeSingle();
    if (res == null) return null;
    return res as Map<String, dynamic>?;
  }

  // Fetch profile row from profiles table
  Future<Map<String, dynamic>?> getProfile(String userId) async {
    final res = await supabase.from('profiles').select('username,full_name,avatar_base64,email').eq('id', userId).maybeSingle();
    if (res == null) return null;
    return res as Map<String, dynamic>?;
  }

  // Change password by reauth then update
  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    final user = supabase.auth.currentUser;
    if (user == null) throw Exception('Not signed in');
    final email = user.email;
    if (email == null) throw Exception('No email on account');

    final signIn = await supabase.auth.signInWithPassword(email: email, password: oldPassword);
    if (signIn.user == null) throw Exception('Current password incorrect');

    await supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<http.Response> deleteAccount({required String email}) async {
    final url = Uri.parse('$_backend/delete-account');
    final body = {'email': email};
    return await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
  }
}