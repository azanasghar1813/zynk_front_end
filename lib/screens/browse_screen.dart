import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class CommunityProject {
  final String id;
  final String title;
  final String? description;
  final String? thumbnailUrl;
  final String? fileUrl;
  String? authorUsername;
  final DateTime? createdAt;
  final String? userId;

  CommunityProject({
    required this.id,
    required this.title,
    this.description,
    this.thumbnailUrl,
    this.fileUrl,
    this.authorUsername,
    this.createdAt,
    this.userId,
  });

  factory CommunityProject.fromMap(Map m) {
    return CommunityProject(
      id: (m['id'] ?? '').toString(),
      title: (m['title'] ?? 'Untitled').toString(),
      description: (m['description'] as String?) ?? '',
      thumbnailUrl: (m['thumbnail_url'] as String?) ?? '',
      fileUrl: (m['file_url'] as String?) ?? '',
      authorUsername: null,
      createdAt: m['created_at'] != null ? DateTime.tryParse(m['created_at'].toString()) : null,
      userId: m['user_id']?.toString(),
    );
  }
}

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<CommunityProject> _projects = [];
  Set<String> _favouriteIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  // Helper to extract a list of rows from Supabase SDK responses of various shapes
  List<dynamic> _rowsFromResponse(dynamic res) {
    try {
      if (res == null) return [];
      if (res is List) return res;
      // SDK sometimes returns an object with .data
      try {
        final d = (res as dynamic).data;
        if (d is List) return d;
      } catch (_) {}
      // Or a Map { data: [...] }
      if (res is Map && res['data'] is List) return List<dynamic>.from(res['data'] as List);
    } catch (_) {}
    return [];
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
    });
    await Future.wait([_loadProjects(), _loadFavourites()]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadProjects() async {
    try {
      final dynamic res = await _supabase
          .from('browse_projects')
          .select('id,title,description,thumbnail_url,file_url,created_at,user_id')
          .eq('is_public', true)
          .order('created_at', ascending: false)
          .limit(200);

      final rows = _rowsFromResponse(res);
      final List<CommunityProject> projects = rows
          .where((e) => e is Map)
          .map((e) => CommunityProject.fromMap(Map<String, dynamic>.from(e as Map)))
          .where((p) => p.id.isNotEmpty)
          .toList();

      // Collect user ids to fetch usernames in a second query (if any)
      final userIds = projects.map((p) => p.userId).whereType<String>().toSet().toList();
      if (userIds.isNotEmpty) {
        try {
          final inClause = '(${userIds.map((u) => '"$u"').join(',')})';
          final dynamic profRes = await _supabase
              .from('profiles')
              .select('id,username')
              .filter('id', 'in', inClause)
              .limit(300);

          final profRows = _rowsFromResponse(profRes);
          final Map<String, String> usernameMap = {};
          for (final r in profRows) {
            if (r is Map && r['id'] != null) {
              usernameMap[r['id'].toString()] = (r['username']?.toString() ?? '');
            }
          }
          for (final p in projects) {
            if (p.userId != null && usernameMap.containsKey(p.userId)) {
              p.authorUsername = usernameMap[p.userId!]!;
            } else {
              p.authorUsername = p.userId != null && p.userId!.isNotEmpty ? p.userId!.substring(0, 8) : 'Unknown';
            }
          }
        } catch (_) {
          for (final p in projects) {
            p.authorUsername = p.userId != null && p.userId!.isNotEmpty ? p.userId!.substring(0, 8) : 'Unknown';
          }
        }
      } else {
        for (final p in projects) {
          p.authorUsername = 'Unknown';
        }
      }

      if (mounted) setState(() => _projects = projects);
    } catch (e) {
      debugPrint('Load projects error: $e');
      if (mounted) {
        setState(() => _projects = []);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load projects: $e')));
      }
    }
  }

  Future<void> _loadFavourites() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        if (mounted) setState(() => _favouriteIds = {});
        return;
      }

      final dynamic favRes = await _supabase.from('favorites').select('browse_project_id').eq('user_id', user.id);
      final rows = _rowsFromResponse(favRes);
      final ids = <String>{};
      for (final r in rows) {
        if (r is Map && r['browse_project_id'] != null) ids.add(r['browse_project_id'].toString());
      }
      if (mounted) setState(() => _favouriteIds = ids);
    } catch (e) {
      debugPrint('loadFavourites error: $e');
      if (mounted) setState(() => _favouriteIds = {});
    }
  }

  Future<void> _toggleFavourite(String projectId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to favourite projects')));
      return;
    }
    final isFav = _favouriteIds.contains(projectId);
    try {
      if (isFav) {
        await _supabase.from('favorites').delete().eq('user_id', user.id).eq('browse_project_id', projectId);
        setState(() => _favouriteIds.remove(projectId));
      } else {
        await _supabase.from('favorites').insert({'user_id': user.id, 'browse_project_id': projectId});
        setState(() => _favouriteIds.add(projectId));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Favourite operation failed: $e')));
    }
  }

  void _openProjectOptions(CommunityProject p) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final isFav = _favouriteIds.contains(p.id);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(leading: const Icon(Icons.remove_red_eye), title: const Text('View'), onTap: () { Navigator.of(ctx).pop(); _openViewer(p); }),
              ListTile(leading: const Icon(Icons.open_in_new), title: const Text('Edit in workspace'), onTap: () { Navigator.of(ctx).pop(); /* implement if needed */ }),
              ListTile(leading: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.red : null), title: Text(isFav ? 'Remove favourite' : 'Add to favourite'), onTap: () { Navigator.of(ctx).pop(); _toggleFavourite(p.id); }),
              ListTile(leading: const Icon(Icons.share), title: const Text('Share'), onTap: () { Navigator.of(ctx).pop(); _share(p); }),
              ListTile(leading: const Icon(Icons.file_download), title: const Text('Download .OBJ'), onTap: () { Navigator.of(ctx).pop(); _download(p.fileUrl); }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openViewer(CommunityProject p) async {
    showDialog(
      context: context,
      builder: (ctx) {
        final content = (p.thumbnailUrl != null && p.thumbnailUrl!.isNotEmpty)
            ? Image.network(p.thumbnailUrl!, fit: BoxFit.contain)
            : const Center(child: Text('No preview available'));
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.transparent,
          child: Container(
            color: Colors.black87,
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (p.description != null && p.description!.isNotEmpty) Text(p.description!, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                Flexible(child: content),
                const SizedBox(height: 12),
                TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _share(CommunityProject p) async {
    try {
      final url = (p.fileUrl?.isNotEmpty ?? false) ? p.fileUrl! : (p.thumbnailUrl ?? '');
      if (url.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to share')));
        return;
      }
      await Share.share(url, subject: p.title);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share failed: $e')));
    }
  }

  Future<void> _download(String? url) async {
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No URL')));
      return;
    }
    final uri = Uri.parse(url);
    if (kIsWeb) {
      if (!await launchUrl(uri, webOnlyWindowName: '_blank')) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open URL')));
      }
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open URL')));
    }
  }

  Widget _buildTile(CommunityProject p) {
    final isFav = _favouriteIds.contains(p.id);
    final author = p.authorUsername ?? 'Unknown';
    return GestureDetector(
      onTap: () => _openProjectOptions(p),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: (p.thumbnailUrl != null && p.thumbnailUrl!.isNotEmpty)
                  ? Image.network(p.thumbnailUrl!, width: 96, height: 72, fit: BoxFit.cover)
                  : Container(width: 96, height: 72, color: Colors.white10, child: const Icon(Icons.image, color: Colors.white24)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text((p.description?.isNotEmpty ?? false) ? (p.description!.length > 70 ? '${p.description!.substring(0, 70)}...' : p.description!) : 'No description', style: TextStyle(color: Colors.white.withOpacity(.75), fontSize: 12)),
                const SizedBox(height: 6),
                Text('By $author', style: TextStyle(color: Colors.white.withOpacity(.6), fontSize: 12)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(children: [
              IconButton(icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.red : Colors.white70), onPressed: () => _toggleFavourite(p.id)),
              IconButton(icon: const Icon(Icons.file_download, color: Colors.white70), onPressed: () => _download(p.fileUrl)),
            ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Browse Community Projects'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _projects.isEmpty
            ? Center(child: Text('No community projects yet.', style: TextStyle(color: Colors.white.withOpacity(.85))))
            : ListView.separated(
          itemCount: _projects.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _buildTile(_projects[i]),
        ),
      ),
    );
  }
}