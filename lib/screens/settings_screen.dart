import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settings = SettingsService.instance;
  final _auth = AuthService();

  // Email controller for "Import from Drive" flow
  final _driveEmailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // listen to needed notifiers
    _settings.themeMode.addListener(_onUpdate);
    _settings.language.addListener(_onUpdate);
    _settings.fontScale.addListener(_onUpdate);

    _settings.showGrid.addListener(_onUpdate);
    _settings.snapGrid.addListener(_onUpdate);
    _settings.snapEdges.addListener(_onUpdate);
    _settings.snapCenters.addListener(_onUpdate);
    _settings.canvasBgMode.addListener(_onUpdate);
    _settings.canvasBgColor.addListener(_onUpdate);
    _settings.showRulers.addListener(_onUpdate);
    _settings.showMeasurements.addListener(_onUpdate);

    _settings.exportFormats.addListener(_onUpdate);
    _settings.importFromDevice.addListener(_onUpdate);
    _settings.importFromCloud.addListener(_onUpdate);
    _settings.importFromProject.addListener(_onUpdate);

    _settings.notifyUpdates.addListener(_onUpdate);
    _settings.notifyTutorials.addListener(_onUpdate);
    _settings.notifyCloud.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _settings.themeMode.removeListener(_onUpdate);
    _settings.language.removeListener(_onUpdate);
    _settings.fontScale.removeListener(_onUpdate);

    _settings.showGrid.removeListener(_onUpdate);
    _settings.snapGrid.removeListener(_onUpdate);
    _settings.snapEdges.removeListener(_onUpdate);
    _settings.snapCenters.removeListener(_onUpdate);
    _settings.canvasBgMode.removeListener(_onUpdate);
    _settings.canvasBgColor.removeListener(_onUpdate);
    _settings.showRulers.removeListener(_onUpdate);
    _settings.showMeasurements.removeListener(_onUpdate);

    _settings.exportFormats.removeListener(_onUpdate);
    _settings.importFromDevice.removeListener(_onUpdate);
    _settings.importFromCloud.removeListener(_onUpdate);
    _settings.importFromProject.removeListener(_onUpdate);

    _settings.notifyUpdates.removeListener(_onUpdate);
    _settings.notifyTutorials.removeListener(_onUpdate);
    _settings.notifyCloud.removeListener(_onUpdate);

    _driveEmailCtrl.dispose();
    super.dispose();
  }

  void _onUpdate() => setState(() {});

  Future<void> _resetDefaults() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Reset settings'),
          content: const Text('Reset all settings to defaults?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Reset')),
          ],
        );
      },
    );
    if (ok != true) return;
    await _settings.resetToDefaults();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings reset to defaults')));
  }

  Future<void> _showRatingDialog() async {
    final rating = await showDialog<int?>(
      context: context,
      builder: (ctx) {
        int selected = 5;
        return AlertDialog(
          title: const Text('Rate Zynk'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('How would you rate the app?'),
              const SizedBox(height: 12),
              StatefulBuilder(builder: (c, set) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final s = i + 1;
                    return IconButton(
                      icon: Icon(s <= selected ? Icons.star : Icons.star_border, color: Colors.amber),
                      onPressed: () => set(() => selected = s),
                    );
                  }),
                );
              }),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(selected), child: const Text('Submit')),
          ],
        );
      },
    );

    if (rating != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Thanks for rating $rating ⭐')));
    }
  }

  Future<void> _exportProject() async {
    final formats = _settings.exportFormats.value;
    if (formats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select an export format')));
      return;
    }
    showDialog(context: context, barrierDismissible: false, builder: (ctx) => const Center(child: CircularProgressIndicator()));
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exported project as: ${formats.first}')));
  }

  Future<void> _importObjectsFrom(String source) async {
    // Source: 'device', 'drive', 'previous'
    showDialog(context: context, barrierDismissible: false, builder: (ctx) => const Center(child: CircularProgressIndicator()));
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported objects from $source')));
  }

  // Helper: select exactly one export format
  void _selectExportFormat(String fmt) {
    final all = ['JPG', 'PNG', 'OBJ'];
    for (final f in all) {
      _settings.toggleExportFormat(f, f == fmt);
    }
  }

  // Helper: select exactly one import source and update the boolean flags in SettingsService
  void _selectImportSource(String source) {
    // source: 'device' | 'drive' | 'previous'
    _settings.setImportFromDevice(source == 'device');
    _settings.setImportFromCloud(source == 'drive'); // repurpose cloud flag as Drive
    _settings.setImportFromProject(source == 'previous');
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = _settings.themeMode.value;
    final language = _settings.language.value;
    final fontScale = _settings.fontScale.value;

    // Determine currently selected export format (first item in list if any)
    final selectedExport = _settings.exportFormats.value.isNotEmpty ? _settings.exportFormats.value.first : '';

    // Determine import selection
    String selectedImport = 'none';
    if (_settings.importFromDevice.value) selectedImport = 'device';
    else if (_settings.importFromCloud.value) selectedImport = 'drive';
    else if (_settings.importFromProject.value) selectedImport = 'previous';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => Navigator.of(context).pop()),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // General
          const Text('General', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            color: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  const Expanded(child: Text('Theme')),
                  DropdownButton<ThemeMode>(
                    value: themeMode,
                    items: const [
                      DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                      DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _settings.setTheme(v); // main.dart listens and applies globally
                    },
                  ),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(child: Text('Language')),
                  DropdownButton<String>(
                    value: language,
                    items: const [
                      DropdownMenuItem(value: 'English', child: Text('English')),
                      DropdownMenuItem(value: 'Español', child: Text('Español')),
                      DropdownMenuItem(value: 'Français', child: Text('Français')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _settings.setLanguage(v);
                    },
                  ),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  const Expanded(child: Text('UI Scale')),
                  DropdownButton<double>(
                    value: fontScale,
                    items: const [
                      DropdownMenuItem(value: 0.85, child: Text('Small')),
                      DropdownMenuItem(value: 1.0, child: Text('Normal')),
                      DropdownMenuItem(value: 1.15, child: Text('Large')),
                      DropdownMenuItem(value: 1.3, child: Text('Huge')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _settings.setFontScale(v);
                    },
                  ),
                ]),
              ]),
            ),
          ),

          const SizedBox(height: 12),

          // Canvas / Workspace Settings
          const Text('Canvas / Workspace Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            color: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                SwitchListTile.adaptive(
                  title: const Text('Show Grid'),
                  value: _settings.showGrid.value,
                  onChanged: (v) => _settings.setShowGrid(v),
                ),
                const SizedBox(height: 6),
                const Align(alignment: Alignment.centerLeft, child: Text('Snapping Options', style: TextStyle(fontWeight: FontWeight.w600))),
                CheckboxListTile(
                  title: const Text('Snap to grid'),
                  value: _settings.snapGrid.value,
                  onChanged: (v) => _settings.setSnapGrid(v ?? false),
                ),
                CheckboxListTile(
                  title: const Text('Snap to object edges'),
                  value: _settings.snapEdges.value,
                  onChanged: (v) => _settings.setSnapEdges(v ?? false),
                ),
                CheckboxListTile(
                  title: const Text('Snap to center points'),
                  value: _settings.snapCenters.value,
                  onChanged: (v) => _settings.setSnapCenters(v ?? false),
                ),
                const SizedBox(height: 6),
                const Align(alignment: Alignment.centerLeft, child: Text('Canvas Background', style: TextStyle(fontWeight: FontWeight.w600))),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<CanvasBackgroundMode>(
                        value: _settings.canvasBgMode.value,
                        items: const [
                          DropdownMenuItem(value: CanvasBackgroundMode.light, child: Text('Light')),
                          DropdownMenuItem(value: CanvasBackgroundMode.dark, child: Text('Dark')),
                          DropdownMenuItem(value: CanvasBackgroundMode.transparent, child: Text('Transparent')),
                          DropdownMenuItem(value: CanvasBackgroundMode.custom, child: Text('Custom')),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          _settings.setCanvasBackgroundMode(v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(onPressed: _pickCanvasColor, child: const Text('Pick Color')),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  title: const Text('Show rulers (top & left)'),
                  value: _settings.showRulers.value,
                  onChanged: (v) => _settings.setShowRulers(v),
                ),
                SwitchListTile.adaptive(
                  title: const Text('Show measurements'),
                  value: _settings.showMeasurements.value,
                  onChanged: (v) => _settings.setShowMeasurements(v),
                ),
              ]),
            ),
          ),

          const SizedBox(height: 12),

          // Import / Export Settings (modified per request)
          const Text('Import / Export Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            color: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Align(alignment: Alignment.centerLeft, child: Text('Export Format (select one)', style: TextStyle(fontWeight: FontWeight.w600))),
                const SizedBox(height: 8),
                // Single-choice radio buttons for export format
                RadioListTile<String>(
                  title: const Text('JPG'),
                  value: 'JPG',
                  groupValue: selectedExport,
                  onChanged: (v) {
                    if (v != null) _selectExportFormat(v);
                  },
                ),
                RadioListTile<String>(
                  title: const Text('PNG'),
                  value: 'PNG',
                  groupValue: selectedExport,
                  onChanged: (v) {
                    if (v != null) _selectExportFormat(v);
                  },
                ),
                RadioListTile<String>(
                  title: const Text('OBJ'),
                  value: 'OBJ',
                  groupValue: selectedExport,
                  onChanged: (v) {
                    if (v != null) _selectExportFormat(v);
                  },
                ),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: ElevatedButton.icon(icon: const Icon(Icons.upload_file), label: const Text('Export Project'), onPressed: _exportProject)),

                const Divider(height: 22),

                const Align(alignment: Alignment.centerLeft, child: Text('Import Objects (select one)', style: TextStyle(fontWeight: FontWeight.w600))),
                const SizedBox(height: 8),

                // Single-choice import options using radio buttons
                RadioListTile<String>(
                  title: const Text('Import from Device'),
                  value: 'device',
                  groupValue: selectedImport,
                  onChanged: (v) {
                    if (v == null) return;
                    _selectImportSource('device');
                  },
                ),

                // Drive option (replaces cloud). When selected, show an email input and an action button.
                RadioListTile<String>(
                  title: const Text('Import from Drive'),
                  value: 'drive',
                  groupValue: selectedImport,
                  onChanged: (v) {
                    if (v == null) return;
                    _selectImportSource('drive');
                  },
                ),
                if (_settings.importFromCloud.value) ...[
                  const SizedBox(height: 6),
                  TextField(
                    controller: _driveEmailCtrl,
                    decoration: const InputDecoration(labelText: 'Google Drive email'),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      final email = _driveEmailCtrl.text.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid email for Drive import')));
                        return;
                      }
                      _importObjectsFrom('Google Drive ($email)');
                    },
                    icon: const Icon(Icons.drive_folder_upload),
                    label: const Text('Import from Google Drive'),
                  ),
                ],

                RadioListTile<String>(
                  title: const Text('Import from previous project'),
                  value: 'previous',
                  groupValue: selectedImport,
                  onChanged: (v) {
                    if (v == null) return;
                    _selectImportSource('previous');
                  },
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(icon: const Icon(Icons.file_upload_outlined), label: const Text('Import Objects'), onPressed: () {
                  // Determine which source is selected and call import
                  if (_settings.importFromDevice.value) {
                    _importObjectsFrom('Device');
                  } else if (_settings.importFromCloud.value) {
                    final email = _driveEmailCtrl.text.trim();
                    _importObjectsFrom('Google Drive${email.isNotEmpty ? ' ($email)' : ''}');
                  } else if (_settings.importFromProject.value) {
                    _importObjectsFrom('Previous Project');
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select an import source first')));
                  }
                }),

              ]),
            ),
          ),

          const SizedBox(height: 12),

          // Notifications
          const Text('Notifications', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            color: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                SwitchListTile.adaptive(
                  title: const Text('New updates'),
                  value: _settings.notifyUpdates.value,
                  onChanged: (v) => _settings.setNotifyUpdates(v),
                ),
                SwitchListTile.adaptive(
                  title: const Text('Tutorials & tips'),
                  value: _settings.notifyTutorials.value,
                  onChanged: (v) => _settings.setNotifyTutorials(v),
                ),
                SwitchListTile.adaptive(
                  title: const Text('Cloud save reminders'),
                  value: _settings.notifyCloud.value,
                  onChanged: (v) => _settings.setNotifyCloud(v),
                ),
              ]),
            ),
          ),

          const SizedBox(height: 12),

          // About
          const Text('About', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            color: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('App version: 0.1.0', style: TextStyle(color: Colors.white.withOpacity(.85))),
                const SizedBox(height: 6),
                const Text('Developer: Zynk Team'),
                const SizedBox(height: 6),
                const Text('License: Copyright © Zynk App 2025'),
                const SizedBox(height: 8),
                Row(children: [
                  ElevatedButton(onPressed: _showRatingDialog, child: const Text('Rate App')),
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: () {
                    showDialog(context: context, builder: (ctx) {
                      return AlertDialog(
                        title: const Text('Terms & Privacy'),
                        content: SingleChildScrollView(child: Text('Terms and privacy placeholder. Provide full policy here for production.')),
                        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close'))],
                      );
                    });
                  }, child: const Text('Terms & Privacy')),
                ]),
                const SizedBox(height: 8),
                const Text('Contact: zynk3d@gmail.com'),
              ]),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _pickCanvasColor() {
    // simple placeholder color pick action (keeps same API as previous code)
    _settings.setCanvasBackgroundColor(const Color(0xFF0F1724));
  }
}