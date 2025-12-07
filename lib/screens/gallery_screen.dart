import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GalleryProject {
  final String id;
  String title;
  final String? thumbnailUrl;
  final String? fileUrl;
  final DateTime? createdAt;
  final bool importedFromBrowse;

  GalleryProject({
    required this.id,
    required this.title,
    this.thumbnailUrl,
    this.fileUrl,
    this.createdAt,
    this.importedFromBrowse = false,
  });

  factory GalleryProject.fromMap(Map m) {
    return GalleryProject(
      id: (m['id'] ?? '').toString(),
      title: (m['title'] ?? 'Untitled').toString(),
      thumbnailUrl: (m['thumbnail_url'] as String?) ?? '',
      fileUrl: (m['file_url'] as String?) ?? '',
      createdAt: m['created_at'] != null ? DateTime.tryParse(m['created_at'].toString()) : null,
      importedFromBrowse: (m['imported_from_browse'] == true) || (m['imported_from_browse']?.toString() == 'true'),
    );
  }
}

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<GalleryProject> _projects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() => _loading = true);
    final user = _supabase.auth.currentUser;
    if (user == null) {
      setState(() {
        _projects = [];
        _loading = false;
      });
      return;
    }

    try {
      final res = await _supabase
          .from('gallery_projects')
          .select('id,title,thumbnail_url,file_url,created_at,imported_from_browse')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      // normalize response shapes
      List<dynamic> rows = [];
      final dyn = res as dynamic;
      if (dyn is List) rows = dyn;
      else {
        try {
          final maybeData = dyn.data;
          if (maybeData is List) rows = List<dynamic>.from(maybeData);
          else if (dyn is Map && dyn['data'] is List) rows = List<dynamic>.from(dyn['data'] as List);
        } catch (_) {
          rows = [];
        }
      }

      final list = rows.map((e) => GalleryProject.fromMap(Map<String, dynamic>.from(e as Map))).toList();

      // Custom sorting: put "Car" first (case-insensitive) if present, otherwise keep createdAt desc
      list.sort((a, b) {
        final aIsCar = a.title.toLowerCase() == 'car';
        final bIsCar = b.title.toLowerCase() == 'car';
        if (aIsCar && !bIsCar) return -1;
        if (bIsCar && !aIsCar) return 1;
        // fallback to createdAt descending
        final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });

      setState(() {
        _projects = list;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _projects = [];
        _loading = false;
      });
    }
  }

  Future<void> _openViewer(GalleryProject project) async {
    showDialog(
      context: context,
      builder: (ctx) {
        Widget content;
        if (project.thumbnailUrl != null && project.thumbnailUrl!.isNotEmpty) {
          content = Image.network(project.thumbnailUrl!, fit: BoxFit.contain);
        } else {
          content = const Center(child: Text('No preview available'));
        }
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.transparent,
          child: GestureDetector(
            onTap: () => Navigator.of(ctx).pop(),
            child: Container(
              color: Colors.black87,
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(project.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Flexible(child: content),
                  const SizedBox(height: 12),
                  TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareProject(GalleryProject project) async {
    try {
      if (project.fileUrl != null && project.fileUrl!.isNotEmpty) {
        await Share.share(project.fileUrl!, subject: project.title);
        return;
      }
      if (project.thumbnailUrl != null && project.thumbnailUrl!.isNotEmpty) {
        await Share.share(project.thumbnailUrl!, subject: project.title);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to share for this project')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share failed: $e')));
    }
  }

  Future<void> _renameProject(GalleryProject project) async {
    final controller = TextEditingController(text: project.title);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename project'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'New title')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;

    try {
      await _supabase.from('gallery_projects').update({'title': result}).eq('id', project.id).eq('user_id', _supabase.auth.currentUser!.id);
      setState(() {
        project.title = result;
        // re-run sort to keep "Car" priority if title changed
        _projects.sort((a, b) {
          final aIsCar = a.title.toLowerCase() == 'car';
          final bIsCar = b.title.toLowerCase() == 'car';
          if (aIsCar && !bIsCar) return -1;
          if (bIsCar && !aIsCar) return 1;
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Renamed')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rename failed: $e')));
    }
  }

  Future<void> _deleteProject(GalleryProject project) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete project'),
        content: const Text('Are you sure you want to delete this imported project? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await _supabase.from('gallery_projects').delete().eq('id', project.id).eq('user_id', _supabase.auth.currentUser!.id);
      setState(() {
        _projects.removeWhere((p) => p.id == project.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleted')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  void _onProjectTap(GalleryProject project) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(leading: const Icon(Icons.remove_red_eye), title: const Text('View'), onTap: () { Navigator.of(ctx).pop(); _openViewer(project); }),
              ListTile(leading: const Icon(Icons.open_in_new), title: const Text('Edit in workspace'), onTap: () { Navigator.of(ctx).pop(); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Edit in workspace (not implemented)'))); }),
              ListTile(leading: const Icon(Icons.drive_file_rename_outline), title: const Text('Rename'), onTap: () { Navigator.of(ctx).pop(); _renameProject(project); }),
              ListTile(leading: const Icon(Icons.share), title: const Text('Share'), onTap: () { Navigator.of(ctx).pop(); _shareProject(project); }),
              if (project.importedFromBrowse)
                ListTile(leading: const Icon(Icons.delete, color: Colors.red), title: const Text('Delete', style: TextStyle(color: Colors.red)), onTap: () { Navigator.of(ctx).pop(); _deleteProject(project); }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGridItem(GalleryProject p) {
    Widget thumb;
    if (p.thumbnailUrl != null && p.thumbnailUrl!.isNotEmpty) {
      thumb = Image.network(p.thumbnailUrl!, fit: BoxFit.cover);
    } else {
      thumb = const Icon(Icons.image, size: 48, color: Colors.white24);
    }

    return GestureDetector(
      onTap: () => _onProjectTap(p),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: thumb),
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                child: Text(p.title, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('Gallery'), backgroundColor: Colors.transparent, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: _projects.isEmpty
            ? Center(child: Text('No projects yet. Add projects to see them here.', style: TextStyle(color: Colors.white.withOpacity(.85))))
            : GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.2),
          itemCount: _projects.length,
          itemBuilder: (_, i) => _buildGridItem(_projects[i]),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadProjects,
        label: const Text('Refresh'),
        icon: const Icon(Icons.refresh),
      ),
    );
  }
}