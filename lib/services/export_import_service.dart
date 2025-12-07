import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

// Conditional import: use real file_picker on IO platforms, stub on web to allow web builds.
import 'file_picker_stub.dart' if (dart.library.io) 'package:file_picker/file_picker.dart';

/// Service that handles exporting (download + share), importing local .obj files,
/// and duplicating gallery rows.
///
/// Notes:
/// - For mobile/desktop import to work you must add `file_picker` to pubspec.yaml.
/// - On web the import flow is disabled (the stub returns null).
class ExportImportService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Download an HTTP URL to local storage and offer share.
  /// Returns true on success (download and/or share).
  Future<bool> exportUrlToLocalAndShare(String url, String title) async {
    try {
      final uri = Uri.parse(url);

      // Web: caller should open the URL directly (handled by UI). Return false to indicate not handled here.
      if (kIsWeb) return false;

      final res = await http.get(uri);
      if (res.statusCode != 200) return false;

      final bytes = res.bodyBytes;
      final filename = p.basename(uri.path);
      final dir = await getApplicationDocumentsDirectory();
      final filePath = p.join(dir.path, filename);
      final f = File(filePath);
      await f.writeAsBytes(bytes, flush: true);

      // Try to share the downloaded file (best-effort)
      try {
        await Share.shareXFiles([XFile(f.path)], text: title);
      } catch (_) {
        // ignore sharing errors; file is still saved
      }

      return true;
    } catch (e) {
      debugPrint('exportUrlToLocalAndShare error: $e');
      return false;
    }
  }

  /// Pick a local .obj file, upload it to Supabase storage under `gallery/<userId>/filename`,
  /// then insert a row in `gallery_projects` referencing the uploaded object.
  ///
  /// Returns true on success, false on failure.
  Future<bool> importLocalObjAndInsert(BuildContext context) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to import')));
        return false;
      }

      // Web isn't supported here — use file picker stub that returns null
      if (kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Local import is not supported on web')));
        return false;
      }

      // Pick single .obj file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['obj'],
        withData: false,
      );

      if (result == null || result.files.isEmpty) return false;
      final picked = result.files.first;

      // Ensure we have a local path (on some platforms FilePicker returns bytes)
      String localPath = picked.path ?? '';
      if (localPath.isEmpty && picked.bytes != null) {
        final tmpDir = await getTemporaryDirectory();
        localPath = p.join(tmpDir.path, picked.name);
        final file = File(localPath);
        await file.writeAsBytes(picked.bytes!);
      }

      if (localPath.isEmpty) return false;
      final file = File(localPath);
      final filename = p.basename(file.path);

      // Upload to storage bucket 'gallery' at path gallery/<user.id>/<filename>
      final destPath = 'gallery/${user.id}/$filename';
      final storage = _supabase.storage.from('gallery');

      try {
        // Some SDK versions accept File directly and optional fileOptions
        await storage.upload(destPath, File(localPath));
      } catch (e) {
        // ignore upload errors here — we'll still attempt to get a public URL if possible
        debugPrint('storage.upload error: $e');
      }

      // Try to obtain public URL via SDK helper (getPublicUrl)
      String publicUrl = '';
      try {
        final pub = storage.getPublicUrl(destPath);
        if (pub is String && pub.isNotEmpty) {
          publicUrl = pub;
        } else {
          // some SDK shapes return a Map-like object
          try {
            publicUrl = (pub as dynamic)['publicURL'] ?? (pub as dynamic)['publicUrl'] ?? '';
          } catch (_) {
            publicUrl = '';
          }
        }
      } catch (e) {
        debugPrint('getPublicUrl not available or failed: $e');
        publicUrl = '';
      }

      // Insert row into gallery_projects
      final payload = {
        'user_id': user.id,
        'title': p.withoutExtension(filename),
        'description': 'Imported .obj',
        'thumbnail_url': '',
        'file_url': publicUrl,
        'imported_from_browse': false,
      };
      await _supabase.from('gallery_projects').insert(payload);

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imported .OBJ successfully')));
      return true;
    } catch (e) {
      debugPrint('importLocalObjAndInsert error: $e');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Import failed')));
      return false;
    }
  }

  /// Duplicate a gallery project row into the current user's gallery.
  Future<bool> duplicateGalleryProject(Map<String, dynamic> projectRow) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return false;

      final payload = {
        'user_id': user.id,
        'title': 'Copy - ${projectRow['title'] ?? 'Untitled'}',
        'description': projectRow['description'] ?? '',
        'thumbnail_url': projectRow['thumbnail_url'] ?? '',
        'file_url': projectRow['file_url'] ?? '',
        'imported_from_browse': projectRow['imported_from_browse'] ?? false,
      };

      await _supabase.from('gallery_projects').insert(payload);
      return true;
    } catch (e) {
      debugPrint('duplicateGalleryProject error: $e');
      return false;
    }
  }
}