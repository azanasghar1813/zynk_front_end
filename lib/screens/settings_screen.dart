// Only changed the robust res.data handling and minor fixes.
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../services/export_import_service.dart';
import '../services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final ExportImportService _ei = ExportImportService();
  bool _tipsEnabled = false;
  bool _professionalMode = false;
  bool _loadingExportList = false;
  List<Map<String, dynamic>> _galleryList = [];
  Timer? _randomTipTimer;

  @override
  void initState() {
    super.initState();
    NotificationService.instance.initialize();
    _loadPreferences();
  }

  @override
  void dispose() {
    _randomTipTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final enabled = await NotificationService.instance.getTipsEnabled();
    setState(() => _tipsEnabled = enabled);
    final prof = await NotificationService.instance.getProfessionalMode();
    setState(() => _professionalMode = prof);
  }

  Future<void> _toggleTips(bool v) async {
    setState(() => _tipsEnabled = v);
    await NotificationService.instance.setTipsEnabled(v);
    if (v) {
      NotificationService.instance.scheduleRandomTips();
    } else {
      NotificationService.instance.cancelScheduledTips();
    }
  }

  Future<void> _toggleProfessionalMode(bool v) async {
    setState(() => _professionalMode = v);
    await NotificationService.instance.setProfessionalMode(v);
  }

  // Load gallery items for Export / Duplicate selection
  Future<void> _loadGalleryList() async {
    setState(() => _loadingExportList = true);
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        setState(() {
          _galleryList = [];
          _loadingExportList = false;
        });
        return;
      }
      final dynamic res = await _supabase
          .from('gallery_projects')
          .select('id,title,thumbnail_url,file_url,created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(200);

      List<Map<String, dynamic>> rows = [];
      if (res is List) {
        rows = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } else {
        try {
          final d = (res as dynamic).data;
          if (d is List) rows = (d as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        } catch (_) {
          rows = [];
        }
      }
      setState(() {
        _galleryList = rows;
      });
    } catch (e) {
      setState(() {
        _galleryList = [];
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load gallery: $e')));
    } finally {
      setState(() => _loadingExportList = false);
    }
  }

  // (rest unchanged — uses _ei etc.)...

  Future<void> _exportFromGalleryFlow() async {
    await _loadGalleryList();
    if (_galleryList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No projects in gallery to export')));
      return;
    }

    final selected = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select project to export'),
        children: _galleryList.map((p) {
          return SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(p),
            child: Row(
              children: [
                if ((p['thumbnail_url'] ?? '').toString().isNotEmpty)
                  Image.network((p['thumbnail_url'] ?? '').toString(), width: 56, height: 42, fit: BoxFit.cover)
                else
                  Container(width: 56, height: 42, color: Colors.white10),
                const SizedBox(width: 10),
                Expanded(child: Text((p['title'] ?? 'Untitled').toString())),
              ],
            ),
          );
        }).toList(),
      ),
    );

    if (selected == null) return;

    final options = <String>[];
    if ((selected['file_url'] ?? '').toString().isNotEmpty) options.add('OBJ');
    if ((selected['thumbnail_url'] ?? '').toString().isNotEmpty) options.add('PNG');
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No exportable file for this project')));
      return;
    }

    final choice = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Export as'), subtitle: Text(selected['title'] ?? 'Project')),
            ...options.map((o) => ListTile(
              leading: Icon(o == 'OBJ' ? Icons.file_present : Icons.image),
              title: Text(o),
              onTap: () => Navigator.of(ctx).pop(o),
            )),
            ListTile(leading: const Icon(Icons.close), title: const Text('Cancel'), onTap: () => Navigator.of(ctx).pop(null)),
          ]),
        );
      },
    );

    if (choice == null) return;
    final url = choice == 'OBJ' ? (selected['file_url'] ?? '') : (selected['thumbnail_url'] ?? '');
    if ((url ?? '').toString().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selected file not available')));
      return;
    }

    final tmp = await _ei.exportUrlToLocalAndShare(url.toString(), selected['title']?.toString() ?? 'project');
    if (!tmp) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Export failed')));
    }
  }

  Future<void> _importLocalObjFlow() async {
    final ok = await _ei.importLocalObjAndInsert(context);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imported .OBJ into your gallery')));
    }
  }

  Future<void> _duplicateFromGalleryFlow() async {
    await _loadGalleryList();
    if (_galleryList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No projects in gallery to duplicate')));
      return;
    }

    final selected = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select project to duplicate'),
        children: _galleryList.map((p) {
          return SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(p),
            child: Row(
              children: [
                if ((p['thumbnail_url'] ?? '').toString().isNotEmpty)
                  Image.network((p['thumbnail_url'] ?? '').toString(), width: 56, height: 42, fit: BoxFit.cover)
                else
                  Container(width: 56, height: 42, color: Colors.white10),
                const SizedBox(width: 10),
                Expanded(child: Text((p['title'] ?? 'Untitled').toString())),
              ],
            ),
          );
        }).toList(),
      ),
    );

    if (selected == null) return;
    final ok = await _ei.duplicateGalleryProject(selected);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Project duplicated in your gallery')));
    }
  }

  Future<void> _sendImmediateTip() async {
    final tip = NotificationService.instance.randomTip();
    await NotificationService.instance.showTipNow(tip);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tip sent')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), backgroundColor: Colors.transparent, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: ListView(
          children: [
            const Text('Export / Import', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),

            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Export project from Gallery'),
              subtitle: const Text('Choose a gallery project and export as .obj or .png'),
              onTap: _exportFromGalleryFlow,
            ),
            const Divider(),

            ListTile(
              leading: const Icon(Icons.file_upload),
              title: const Text('Import .OBJ from device'),
              subtitle: const Text('Select a .obj file and upload it to your gallery'),
              onTap: _importLocalObjFlow,
            ),

            ListTile(
              leading: const Icon(Icons.call_split),
              title: const Text('Duplicate existing gallery project'),
              subtitle: const Text('Pick an existing gallery project to copy (useful to branch edits)'),
              onTap: _duplicateFromGalleryFlow,
            ),

            const SizedBox(height: 20),
            const Text('Tutorial & Tips', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Enable tips & notifications'),
              value: _tipsEnabled,
              onChanged: (v) => _toggleTips(v),
            ),
            ListTile(
              leading: const Icon(Icons.flash_on),
              title: const Text('Send a tip now'),
              onTap: _sendImmediateTip,
            ),
            const SizedBox(height: 10),
            const Text('Professional', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Professional mode'),
              subtitle: const Text('Enable concise/professional tips and UI adjustments'),
              value: _professionalMode,
              onChanged: (v) => _toggleProfessionalMode(v),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              icon: const Icon(Icons.done),
              label: const Text('Close'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}