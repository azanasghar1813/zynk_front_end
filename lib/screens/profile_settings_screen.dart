import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/user_state.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _oldPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();

  String? _imageBase64;
  bool _loading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadFromUser();
    _loadSavedImage();
  }

  Future<void> _loadSavedImage() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      _imageBase64 = sp.getString('profile_image_data');
      // ensure UserState has cached image for UI too
      if (_imageBase64 != null && _imageBase64!.isNotEmpty) {
        UserState.avatarBase64.value = _imageBase64;
      }
    });
  }

  Future<void> _saveImageData(String base64) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('profile_image_data', base64);
    setState(() => _imageBase64 = base64);
    // Update UserState immediately so UI reflects change
    UserState.avatarBase64.value = base64;
  }

  Future<void> _loadFromUser() async {
    final user = AuthService().supabase.auth.currentUser;
    if (user == null) return;
    // Try to load profile row (this will pick up avatar_base64 if saved server-side)
    final profile = await AuthService().getProfile(user.id);
    setState(() {
      _usernameCtrl.text = profile?['username'] ?? user.userMetadata?['username'] ?? '';
      _fullNameCtrl.text = profile?['full_name'] ?? user.userMetadata?['full_name'] ?? '';
      _emailCtrl.text = profile?['email'] ?? user.email ?? '';
      final serverAvatar = profile?['avatar_base64'] as String?;
      if (serverAvatar != null && serverAvatar.isNotEmpty) {
        _imageBase64 = serverAvatar;
        UserState.avatarBase64.value = serverAvatar;
        // cache locally
        SharedPreferences.getInstance().then((sp) => sp.setString('profile_image_data', serverAvatar));
      }
      // also set full name & username into UserState so drawer/home reflect it
      if (_fullNameCtrl.text.trim().isNotEmpty) UserState.fullName.value = _fullNameCtrl.text.trim();
      if (_usernameCtrl.text.trim().isNotEmpty) UserState.username.value = _usernameCtrl.text.trim();
    });
  }

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
    if (file == null) return;

    final bytes = await file.readAsBytes();
    final b64 = base64Encode(bytes);
    // Save locally & update UI
    await _saveImageData(b64);

    // Save to profiles table so it persists server-side and update notifiers from server response
    final user = AuthService().supabase.auth.currentUser;
    if (user != null) {
      try {
        final resp = await AuthService().upsertProfile(avatarBase64: b64);
        if (resp != null) {
          // update notifiers from server response (if present)
          final serverAvatar = resp['avatar_base64'] as String?;
          if (serverAvatar != null && serverAvatar.isNotEmpty) {
            UserState.avatarBase64.value = serverAvatar;
            final sp = await SharedPreferences.getInstance();
            await sp.setString('profile_image_data', serverAvatar);
          }
          final fn = resp['full_name'] as String?;
          if (fn != null && fn.isNotEmpty) UserState.fullName.value = fn;
          final un = resp['username'] as String?;
          if (un != null && un.isNotEmpty) UserState.username.value = un;
        }
      } catch (_) {
        // ignore server write failure here — local cache still allows UI preview
      }
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _loading = true);
    try {
      final storedBase64 = _imageBase64;
      final resp = await AuthService().upsertProfile(
        username: _usernameCtrl.text.trim().isEmpty ? null : _usernameCtrl.text.trim(),
        fullName: _fullNameCtrl.text.trim().isEmpty ? null : _fullNameCtrl.text.trim(),
        avatarBase64: storedBase64,
      );

      // Update UserState and local cache from server response (resp may be null if upsert returned nothing)
      if (resp != null && resp is Map<String, dynamic>) {
        final serverAvatar = resp['avatar_base64'] as String?;
        if (serverAvatar != null && serverAvatar.isNotEmpty) {
          UserState.avatarBase64.value = serverAvatar;
          final sp = await SharedPreferences.getInstance();
          await sp.setString('profile_image_data', serverAvatar);
        } else if (storedBase64 != null && storedBase64.isNotEmpty) {
          // ensure local cache used if server didn't return avatar
          UserState.avatarBase64.value = storedBase64;
          final sp = await SharedPreferences.getInstance();
          await sp.setString('profile_image_data', storedBase64);
        }

        final fn = resp['full_name'] as String?;
        if (fn != null && fn.isNotEmpty) {
          UserState.fullName.value = fn;
        } else if (_fullNameCtrl.text.trim().isNotEmpty) {
          UserState.fullName.value = _fullNameCtrl.text.trim();
        }

        final un = resp['username'] as String?;
        if (un != null && un.isNotEmpty) {
          UserState.username.value = un;
        } else if (_usernameCtrl.text.trim().isNotEmpty) {
          UserState.username.value = _usernameCtrl.text.trim();
        }
      } else {
        // Fallback: update notifiers from local fields
        if (_imageBase64 != null && _imageBase64!.isNotEmpty) {
          UserState.avatarBase64.value = _imageBase64;
          final sp = await SharedPreferences.getInstance();
          await sp.setString('profile_image_data', _imageBase64!);
        }
        if (_fullNameCtrl.text.trim().isNotEmpty) UserState.fullName.value = _fullNameCtrl.text.trim();
        if (_usernameCtrl.text.trim().isNotEmpty) UserState.username.value = _usernameCtrl.text.trim();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changePassword() async {
    final oldP = _oldPassCtrl.text.trim();
    final newP = _newPassCtrl.text.trim();
    if (oldP.isEmpty || newP.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter current and new password (6+ chars)')));
      return;
    }

    setState(() => _loading = true);
    try {
      await AuthService().changePassword(oldPassword: oldP, newPassword: newP);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
      _oldPassCtrl.clear();
      _newPassCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Change password failed: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildAvatar() {
    if (_imageBase64 != null && _imageBase64!.isNotEmpty) {
      final bytes = base64Decode(_imageBase64!);
      return ClipOval(child: Image.memory(bytes, width: 100, height: 100, fit: BoxFit.cover));
    }
    final user = AuthService().supabase.auth.currentUser;
    final display = user != null ? (user.userMetadata?['username'] ?? user.email ?? 'U') : 'U';
    return CircleAvatar(radius: 50, child: Text(display.isNotEmpty ? display[0].toUpperCase() : 'U'));
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _oldPassCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile'), backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              _buildAvatar(),
              const SizedBox(height: 10),
              TextButton.icon(onPressed: _pickImage, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Change profile picture')),
              const SizedBox(height: 12),
              TextField(controller: _fullNameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
              const SizedBox(height: 10),
              TextField(controller: _usernameCtrl, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 10),
              TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email'), enabled: false),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _loading ? null : _saveProfile, child: _loading ? const CircularProgressIndicator() : const Text('Save'))),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 12),
              Text('Change password', style: TextStyle(color: Colors.white.withOpacity(.85))),
              const SizedBox(height: 8),
              TextField(controller: _oldPassCtrl, decoration: const InputDecoration(labelText: 'Current password'), obscureText: true),
              const SizedBox(height: 8),
              TextField(controller: _newPassCtrl, decoration: const InputDecoration(labelText: 'New password (6+ chars)'), obscureText: true),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _loading ? null : _changePassword, child: const Text('Change password'))),
            ],
          ),
        ),
      ),
    );
  }
}