import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../services/user_state.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _loadingRecent = true;
  Map<String, dynamic>? _recentProject; // id, title, thumbnail_url, file_url, created_at, source: 'gallery'|'browse'

  @override
  void initState() {
    super.initState();
    _loadRecentProject();
  }

  // Loads the most recent project. First tries user's gallery (latest by created_at).
  // If none found, falls back to latest public browse project.
  Future<void> _loadRecentProject() async {
    setState(() {
      _loadingRecent = true;
      _recentProject = null;
    });

    try {
      final user = _supabase.auth.currentUser;

      // 1) Try gallery (only for signed-in users)
      if (user != null) {
        final dynamic gRes = await _supabase
            .from('gallery_projects')
            .select('id,title,thumbnail_url,file_url,created_at,imported_from_browse')
            .eq('user_id', user.id)
            .order('created_at', ascending: false)
            .limit(1);

        dynamic gro;
        if (gRes is List) {
          gro = gRes.isNotEmpty ? gRes.first : null;
        } else {
          try {
            // Some SDK versions return an object with `.data`
            final maybeData = gRes.data;
            gro = (maybeData is List && maybeData.isNotEmpty) ? maybeData[0] : null;
          } catch (_) {
            gro = null;
          }
        }

        if (gro != null) {
          setState(() {
            _recentProject = Map<String, dynamic>.from(gro as Map);
            _recentProject!['source'] = 'gallery';
            _loadingRecent = false;
          });
          return;
        }
      }

      // 2) Fallback: latest public browse project
      final dynamic bRes = await _supabase
          .from('browse_projects')
          .select('id,title,thumbnail_url,file_url,created_at,profiles(username)')
          .eq('is_public', true)
          .order('created_at', ascending: false)
          .limit(1);

      dynamic bro;
      if (bRes is List) {
        bro = bRes.isNotEmpty ? bRes.first : null;
      } else {
        try {
          final maybeData = bRes.data;
          bro = (maybeData is List && maybeData.isNotEmpty) ? maybeData[0] : null;
        } catch (_) {
          bro = null;
        }
      }

      if (bro != null) {
        setState(() {
          _recentProject = Map<String, dynamic>.from(bro as Map);
          _recentProject!['source'] = 'browse';
          _loadingRecent = false;
        });
        return;
      }

      setState(() {
        _recentProject = null;
        _loadingRecent = false;
      });
    } catch (_) {
      setState(() {
        _recentProject = null;
        _loadingRecent = false;
      });
    }
  }

  Future<void> _shareRecentProject() async {
    final project = _recentProject;
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No recent project to share')));
      return;
    }

    final fileUrl = (project['file_url'] ?? '').toString();
    final thumbUrl = (project['thumbnail_url'] ?? '').toString();
    final url = fileUrl.isNotEmpty ? fileUrl : (thumbUrl.isNotEmpty ? thumbUrl : '');
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No file available to share')));
      return;
    }

    try {
      await Share.share(url, subject: project['title'] ?? 'Project');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share failed: $e')));
    }
  }

  Future<void> _exportRecentProject() async {
    final project = _recentProject;
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No recent project to export')));
      return;
    }

    final fileUrl = (project['file_url'] ?? '').toString();
    final thumbUrl = (project['thumbnail_url'] ?? '').toString();

    // Ask user: export as .obj or .png (only show choices if available)
    final options = <String>[];
    if (fileUrl.isNotEmpty) options.add('OBJ');
    if (thumbUrl.isNotEmpty) options.add('PNG');

    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No file available to export')));
      return;
    }

    final choice = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Export as'), subtitle: Text(project['title'] ?? 'Project')),
            ...options.map((opt) {
              return ListTile(
                leading: Icon(opt == 'OBJ' ? Icons.file_present : Icons.image),
                title: Text(opt),
                onTap: () => Navigator.of(ctx).pop(opt),
              );
            }),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(ctx).pop(null),
            )
          ]),
        );
      },
    );

    if (choice == null) return;
    final urlToUse = choice == 'OBJ' ? fileUrl : thumbUrl;
    if (urlToUse.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Selected file type not available')));
      return;
    }

    final uri = Uri.parse(urlToUse);

    if (kIsWeb) {
      // On web just open the file URL in a new tab to let user download
      if (!await launchUrl(uri, webOnlyWindowName: '_blank')) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open file URL')));
      }
      return;
    }

    // Mobile / Desktop: download and save locally then offer to share
    try {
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

      // Ask user if they want to share the file
      final shareNow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Export complete'),
          content: Text('Saved to:\n${file.path}\n\nWould you like to share it now?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('No')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Share')),
          ],
        ),
      );

      if (shareNow == true) {
        try {
          await Share.shareXFiles([XFile(file.path)], text: project['title'] ?? 'Project');
        } catch (_) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Share failed')));
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Widget _recentProjectPanel() {
    // Heading + preview; no date/time shown
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8.0),
          child: Text(
            'Recent project',
            style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        Container(
          height: 110,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
          child: _loadingRecent
              ? const Center(child: CircularProgressIndicator())
              : _recentProject == null
              ? const Center(child: Text('No recent projects', style: TextStyle(color: Colors.white70)))
              : Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _recentProject!['thumbnail_url'] != null && (_recentProject!['thumbnail_url'] as String).isNotEmpty
                    ? Image.network((_recentProject!['thumbnail_url'] as String), width: 120, height: 94, fit: BoxFit.cover)
                    : Container(width: 120, height: 94, color: Colors.white10, child: const Icon(Icons.image, color: Colors.white24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  (_recentProject!['title'] ?? 'Untitled').toString(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Utility: navigate and refresh recent when returning
  Future<void> _pushNamedAndRefresh(String route) async {
    await Navigator.pushNamed(context, route);
    await _loadRecentProject();
  }

  @override
  Widget build(BuildContext context) {
    // Keep most of your existing HomeScreen UI but plug in the recent panel + export/share actions
    return Scaffold(
      drawer: _AppDrawer(onReturnRefresh: _loadRecentProject),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0B1020), Color(0xFF0F1724)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              children: [
                // Top row preserved (avatar, welcome, logo)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Builder(builder: (ctx) {
                      return InkWell(
                        onTap: () => Scaffold.of(ctx).openDrawer(),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          child: ValueListenableBuilder<String?>(
                            valueListenable: UserState.avatarBase64,
                            builder: (_, avatarB64, __) {
                              if (avatarB64 != null && avatarB64.isNotEmpty) {
                                try {
                                  final bytes = base64Decode(avatarB64);
                                  return CircleAvatar(
                                    radius: 23,
                                    backgroundColor: Colors.transparent,
                                    child: ClipOval(
                                      child: Image.memory(bytes, width: 46, height: 46, fit: BoxFit.cover),
                                    ),
                                  );
                                } catch (_) {}
                              }
                              return CircleAvatar(
                                radius: 23,
                                backgroundColor: Colors.white10,
                                child: ValueListenableBuilder<String>(
                                  valueListenable: UserState.username,
                                  builder: (_, val, __) {
                                    final ch = val.isNotEmpty ? val[0].toUpperCase() : 'U';
                                    return Text(ch, style: const TextStyle(color: Colors.white));
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ValueListenableBuilder<String>(
                        valueListenable: UserState.username,
                        builder: (_, username, __) {
                          final display = username.isNotEmpty
                              ? username
                              : (AuthService().supabase.auth.currentUser?.userMetadata?['username'] ??
                              AuthService().supabase.auth.currentUser?.email ??
                              'Guest');
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Welcome ',
                                      style: TextStyle(color: Colors.white.withOpacity(.92), fontSize: 20, fontWeight: FontWeight.w600),
                                    ),
                                    TextSpan(
                                      text: display,
                                      style: const TextStyle(color: Color(0xFF7CFC00), fontSize: 20, fontWeight: FontWeight.w800),
                                    ),
                                    TextSpan(
                                      text: ' to Zynk (-_-)',
                                      style: TextStyle(color: Colors.white.withOpacity(.92), fontSize: 20, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                '( A powerful 3D - editor )',
                                style: TextStyle(color: Colors.white, fontSize: 16),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        color: Colors.white.withOpacity(.04),
                        padding: const EdgeInsets.all(8),
                        child: Image.asset(
                          'assets/images/logo.png',
                          height: 56,
                          width: 56,
                          fit: BoxFit.contain,
                          errorBuilder: (context, _, __) => const Icon(
                            Icons.adb_rounded,
                            size: 42,
                            color: Colors.white24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        // Menu Card (kept compact)
                        _MenuCard(
                          child: Column(
                            children: [
                              _MenuItemWithStart(
                                icon: Icons.add_box_outlined,
                                label: 'New Project',
                                description: '',
                                onTap: () => Navigator.pushNamed(context, '/new_project'),
                              ),
                              const SizedBox(height: 12),
                              _MenuItem(
                                icon: Icons.folder_open,
                                label: 'Open from Device',
                                description: '',
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Open from device')));
                                },
                              ),
                              const SizedBox(height: 12),
                              _MenuItem(
                                icon: Icons.public,
                                label: 'Browse',
                                description: '',
                                onTap: () => _pushNamedAndRefresh('/browse'),
                              ),
                              const SizedBox(height: 12),
                              _MenuItem(
                                icon: Icons.photo_library,
                                label: 'Gallery',
                                description: '',
                                onTap: () => _pushNamedAndRefresh('/gallery'),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Recent Project panel + Export/Share column
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _recentProjectPanel()),
                            const SizedBox(width: 12),
                            Column(
                              children: [
                                _SmallActionButton(icon: Icons.upload_file, label: 'Export', onTap: _exportRecentProject),
                                const SizedBox(height: 10),
                                _SmallActionButton(icon: Icons.share, label: 'Share', onTap: _shareRecentProject),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),

                // Footer
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    '© 2025 Zynk. All rights reserved.',
                    style: TextStyle(color: Colors.white.withOpacity(.55), fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),

                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: 0.0,
                        color: Colors.greenAccent.shade400,
                        backgroundColor: Colors.white10,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('v0.1.0', style: TextStyle(color: Colors.white.withOpacity(.55), fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Drawer and helper widgets below (slightly adapted)
class _AppDrawer extends StatelessWidget {
  final VoidCallback? onReturnRefresh;
  const _AppDrawer({this.onReturnRefresh});

  @override
  Widget build(BuildContext context) {
    final supaUser = AuthService().supabase.auth.currentUser;
    final email = supaUser?.email ?? '';

    return Drawer(
      backgroundColor: const Color(0xFF0B1020),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(color: Colors.white.withOpacity(.02), border: Border(bottom: BorderSide(color: Colors.white10))),
              child: Row(
                children: [
                  ValueListenableBuilder<String?>(
                    valueListenable: UserState.avatarBase64,
                    builder: (_, avatarB64, __) {
                      if (avatarB64 != null && avatarB64.isNotEmpty) {
                        try {
                          final bytes = base64Decode(avatarB64);
                          return CircleAvatar(radius: 34, backgroundColor: Colors.transparent, child: ClipOval(child: Image.memory(bytes, width: 68, height: 68, fit: BoxFit.cover)));
                        } catch (_) {}
                      }
                      return CircleAvatar(radius: 34, backgroundColor: Colors.white10, child: ValueListenableBuilder<String>(
                        valueListenable: UserState.username,
                        builder: (_, val, __) => Text(val.isNotEmpty ? val[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white)),
                      ));
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ValueListenableBuilder<String?>(
                        valueListenable: UserState.fullName,
                        builder: (_, full, __) {
                          if (full != null && full.isNotEmpty) {
                            return Text(full, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16));
                          }
                          return ValueListenableBuilder<String>(
                            valueListenable: UserState.username,
                            builder: (_, username, __) => Text(username, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(email, style: TextStyle(color: Colors.white.withOpacity(.7), fontSize: 12)),
                    ]),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            ListTile(
              leading: const Icon(Icons.person_outline, color: Colors.white),
              title: const Text('Profile', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/profile_settings').then((_) => onReturnRefresh?.call());
              },
            ),

            ListTile(
              leading: const Icon(Icons.settings, color: Colors.white),
              title: const Text('Settings', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/settings').then((_) => onReturnRefresh?.call());
              },
            ),

            ListTile(
              leading: const Icon(Icons.switch_account, color: Colors.white),
              title: const Text('Switch account', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(context);
                await AuthService().signOut();
                if (context.mounted) Navigator.pushReplacementNamed(context, '/');
              },
            ),
            ListTile(
              leading: const Icon(Icons.help_outline, color: Colors.white),
              title: const Text('Help / Tutorial', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/tutorial').then((_) => onReturnRefresh?.call());
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.white),
              title: const Text('About us', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/about').then((_) => onReturnRefresh?.call());
              },
            ),
            const Spacer(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: InkWell(
                onTap: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Sign out'),
                      content: const Text('Are you sure you want to sign out?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
                        ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sign out')),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await AuthService().signOut();
                    if (context.mounted) Navigator.pushReplacementNamed(context, '/');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.red.shade700.withOpacity(.12),
                    border: Border.all(color: Colors.red.shade700.withOpacity(.22)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.red.shade700),
                        child: const Icon(Icons.logout_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text('Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                            const SizedBox(height: 4),
                            Text('Sign out of your account', style: TextStyle(color: Colors.white.withOpacity(.7), fontSize: 12), textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// UI helper widgets (Menu card / items / mini panel)
class _MenuCard extends StatelessWidget {
  final Widget child;
  const _MenuCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: child,
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;
  final Color? accentColor;

  const _MenuItem({required this.icon, required this.label, required this.description, required this.onTap, this.accentColor});

  @override
  Widget build(BuildContext context) {
    final Color circleColor = accentColor ?? Colors.blueGrey.shade700;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: Colors.transparent,
            border: Border.all(color: Colors.white10),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(.25), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(shape: BoxShape.circle, color: circleColor), child: Icon(icon, color: Colors.white, size: 22)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15), textAlign: TextAlign.center),
                  if (description.isNotEmpty) const SizedBox(height: 4),
                  if (description.isNotEmpty) Text(description, style: TextStyle(color: Colors.white.withOpacity(.7), fontSize: 12), textAlign: TextAlign.center),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItemWithStart extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;

  const _MenuItemWithStart({required this.icon, required this.label, required this.description, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _MenuItem(icon: icon, label: label, description: description, onTap: onTap, accentColor: Colors.green.shade700)),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onTap,
          child: Container(width: 58, height: 58, decoration: BoxDecoration(color: Colors.green.shade600, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.green.shade900.withOpacity(.18), blurRadius: 12, offset: const Offset(0, 6))]), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28)),
        ),
      ],
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SmallActionButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: Container(width: 78, padding: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(color: Colors.white.withOpacity(.03), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)), child: Column(children: [Icon(icon, color: Colors.white70, size: 20), const SizedBox(height: 6), Text(label, style: TextStyle(color: Colors.white.withOpacity(.8), fontSize: 12))])));
  }
}