import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

/// Share the most recent gallery project for the signed-in user.
/// Looks up the latest row in `gallery_projects` for the current user
/// and shares file_url (fallback: thumbnail_url).
Future<void> shareRecentProject(BuildContext context) async {
  final supabase = Supabase.instance.client;
  final user = supabase.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to share projects')));
    return;
  }

  try {
    final dynamic res = await supabase
        .from('gallery_projects')
        .select('id,title,file_url,thumbnail_url,created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(1);

    dynamic row;
    if (res is List) {
      row = res.isNotEmpty ? res.first : null;
    } else {
      try {
        final maybeData = res.data;
        row = (maybeData is List && maybeData.isNotEmpty) ? maybeData[0] : null;
      } catch (_) {
        row = null;
      }
    }

    if (row == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No recent project to share')));
      return;
    }

    final fileUrl = (row['file_url'] ?? '').toString();
    final thumbUrl = (row['thumbnail_url'] ?? '').toString();
    final title = (row['title'] ?? 'Project').toString();

    if (fileUrl.isNotEmpty) {
      await Share.share(fileUrl, subject: title);
    } else if (thumbUrl.isNotEmpty) {
      await Share.share(thumbUrl, subject: title);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to share')));
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share failed: $e')));
  }
}

/// Export the most recent gallery project for the signed-in user.
/// Downloads the file (OBJ / PNG) and saves locally, then offers to share it.
/// - On web: opens the file URL in a new tab so user can download.
/// - On mobile/desktop: downloads to app documents directory and offers share.
Future<void> exportRecentProject(BuildContext context) async {
  final supabase = Supabase.instance.client;
  final user = supabase.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to export projects')));
    return;
  }

  try {
    final dynamic res = await supabase
        .from('gallery_projects')
        .select('id,title,file_url,thumbnail_url,created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(1);

    dynamic row;
    if (res is List) {
      row = res.isNotEmpty ? res.first : null;
    } else {
      try {
        final maybeData = res.data;
        row = (maybeData is List && maybeData.isNotEmpty) ? maybeData[0] : null;
      } catch (_) {
        row = null;
      }
    }

    if (row == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No recent project to export')));
      return;
    }

    final fileUrl = (row['file_url'] ?? '').toString();
    final thumbUrl = (row['thumbnail_url'] ?? '').toString();
    final title = (row['title'] ?? 'Project').toString();
    final urlToUse = fileUrl.isNotEmpty ? fileUrl : (thumbUrl.isNotEmpty ? thumbUrl : '');

    if (urlToUse.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No file available to export')));
      return;
    }

    final uri = Uri.parse(urlToUse);

    if (kIsWeb) {
      // On web open the file URL in a new tab so user can download
      if (!await launchUrl(uri, webOnlyWindowName: '_blank')) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open file URL')));
      }
      return;
    }

    // Mobile / Desktop: download file bytes and save to app documents directory
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Download failed: HTTP ${response.statusCode}')));
      return;
    }

    final bytes = response.bodyBytes;
    final filename = p.basename(uri.path);
    final dir = await getApplicationDocumentsDirectory();
    final savedPath = p.join(dir.path, filename);
    final file = File(savedPath);
    await file.writeAsBytes(bytes, flush: true);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));

    // Offer to share the downloaded file
    try {
      await Share.shareXFiles([XFile(file.path)], text: title);
    } catch (_) {
      // If share fails, at least inform user where file was saved
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
  }
}