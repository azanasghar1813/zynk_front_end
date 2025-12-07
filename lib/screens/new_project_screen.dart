import 'dart:math';
import 'package:flutter/material.dart';
import '../services/settings_service.dart';

enum CameraMode { orbit, free, firstPerson }
enum SelectionMode { single, multi, box, lasso }
enum Tool { none, move, rotate, scale, subdivide }

class NewProjectScreen extends StatefulWidget {
  const NewProjectScreen({super.key});

  @override
  State<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends State<NewProjectScreen> {
  final _settings = SettingsService.instance;

  // Simulated scene state
  final List<String> _objects = [];
  String? _selectedObject;
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];

  // Local UI state (added the previously-missing fields)
  bool _gridVisible = true;
  bool _grabMode = false;
  bool _zoomActive = false;

  CameraMode _cameraMode = CameraMode.orbit;
  SelectionMode _selectionMode = SelectionMode.single;
  Tool _activeTool = Tool.none;
  bool _isSaving = false;
  String _projectName = 'Untitled Project';
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();

    // Listen for settings changes which affect the viewport and tray.
    _settings.showGrid.addListener(_onSettingsChanged);
    _settings.canvasBgColor.addListener(_onSettingsChanged);
    _settings.canvasBgMode.addListener(_onSettingsChanged);
    _settings.showRulers.addListener(_onSettingsChanged);
    _settings.showMeasurements.addListener(_onSettingsChanged);
    _settings.snapGrid.addListener(_onSettingsChanged);
    _settings.snapEdges.addListener(_onSettingsChanged);
    _settings.snapCenters.addListener(_onSettingsChanged);

    // Defer adding default object until after first frame so inherited widgets are available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_objects.isEmpty) {
        _addObject('Cube', showSnack: false);
      }
    });
  }

  @override
  void dispose() {
    _settings.showGrid.removeListener(_onSettingsChanged);
    _settings.canvasBgColor.removeListener(_onSettingsChanged);
    _settings.canvasBgMode.removeListener(_onSettingsChanged);
    _settings.showRulers.removeListener(_onSettingsChanged);
    _settings.showMeasurements.removeListener(_onSettingsChanged);
    _settings.snapGrid.removeListener(_onSettingsChanged);
    _settings.snapEdges.removeListener(_onSettingsChanged);
    _settings.snapCenters.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() => setState(() {});

  String _newId() => DateTime.now().millisecondsSinceEpoch.toString() + '_' + _rng.nextInt(999).toString();

  void _pushHistory(String action) {
    _undoStack.add(action);
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to undo')));
      return;
    }
    final last = _undoStack.removeLast();
    _redoStack.add(last);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Undo: $last')));
  }

  void _redo() {
    if (_redoStack.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to redo')));
      return;
    }
    final item = _redoStack.removeLast();
    _undoStack.add(item);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Redo: $item')));
  }

  void _addObject(String type, {bool showSnack = true}) {
    final name = '$type ${_objects.length + 1}';
    setState(() {
      _objects.add(name);
      _selectedObject = name;
      _pushHistory('add:$name');
    });
    if (showSnack) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $type')));
  }

  void _deleteSelected() {
    if (_selectedObject == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No object selected')));
      return;
    }
    final obj = _selectedObject!;
    setState(() {
      _objects.remove(obj);
      _pushHistory('delete:$obj');
      _selectedObject = _objects.isNotEmpty ? _objects.last : null;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Deleted $obj')));
  }

  // Simple snap: if snapGrid enabled, round position to grid step.
  Offset _snapPosition(Offset raw, {double step = 24.0}) {
    double x = raw.dx, y = raw.dy;
    if (_settings.snapGrid.value) {
      x = (x / step).roundToDouble() * step;
      y = (y / step).roundToDouble() * step;
    }
    return Offset(x, y);
  }

  Future<void> _saveFile() async {
    final format = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Save project'), subtitle: const Text('Choose export format')),
            ListTile(leading: const Icon(Icons.insert_drive_file), title: const Text('OBJ (.obj)'), onTap: () => Navigator.of(ctx).pop('obj')),
            ListTile(leading: const Icon(Icons.file_copy), title: const Text('FBX (.fbx)'), onTap: () => Navigator.of(ctx).pop('fbx')),
            ListTile(leading: const Icon(Icons.save_as), title: const Text('Blend-like (.blend)'), onTap: () => Navigator.of(ctx).pop('blend')),
            ListTile(leading: const Icon(Icons.close), title: const Text('Cancel'), onTap: () => Navigator.of(ctx).pop(null)),
          ]),
        );
      },
    );

    if (format == null) return;
    setState(() => _isSaving = true);
    _pushHistory('save:$format');
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved as .$format')));
  }

  Future<void> _renameProject() async {
    final ctrl = TextEditingController(text: _projectName);
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Rename project'),
          content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Project name'), autofocus: true),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: const Text('Rename')),
          ],
        );
      },
    );
    if (result != null && result.isNotEmpty) {
      setState(() => _projectName = result);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Project renamed to "$_projectName"')));
    }
  }

  Widget _buildTopToolbar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop()),
            const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                onTap: _renameProject,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(_projectName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white), overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('Tap to rename', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11)),
                  ],
                ),
              ),
            ),
            IconButton(tooltip: 'Save', icon: const Icon(Icons.save), onPressed: _isSaving ? null : _saveFile),
            IconButton(tooltip: 'New', icon: const Icon(Icons.note_add_outlined), onPressed: () => _addObject('Cube')),
            IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _undo),
            IconButton(tooltip: 'Redo', icon: const Icon(Icons.redo), onPressed: _redo),
          ],
        ),
      ),
    );
  }

  Widget _buildRightToolStrip() {
    Widget circ(IconData icon, VoidCallback onTap, {Color? bg}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap,
          child: CircleAvatar(radius: 22, backgroundColor: bg ?? Colors.black87, child: Icon(icon, color: Colors.white)),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        circ(Icons.add_box_outlined, () => _openAddPanel(), bg: Colors.green.shade700),
        circ(Icons.pan_tool, () => setState(() => _grabMode = !_grabMode)),
        circ(Icons.grid_on, () => setState(() => _gridVisible = !(_gridVisible))),
        circ(Icons.search, () => setState(() => _zoomActive = !_zoomActive)),
        circ(Icons.more_horiz, () => _openViewportOptions()),
      ],
    );
  }

  void _openAddPanel() {
    showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Add Object'), subtitle: const Text('Choose a primitive to add')),
            ListTile(leading: const Icon(Icons.crop_square), title: const Text('Cube'), onTap: () => Navigator.of(ctx).pop('Cube')),
            ListTile(leading: const Icon(Icons.circle_outlined), title: const Text('Sphere'), onTap: () => Navigator.of(ctx).pop('Sphere')),
            ListTile(leading: const Icon(Icons.blur_circular), title: const Text('Torus'), onTap: () => Navigator.of(ctx).pop('Torus')),
            ListTile(leading: const Icon(Icons.close), title: const Text('Cancel'), onTap: () => Navigator.of(ctx).pop(null)),
          ]),
        );
      },
    ).then((res) {
      if (res != null) _addObject(res);
    });
  }

  void _openViewportOptions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.settings), title: const Text('Camera settings'), onTap: () => Navigator.of(ctx).pop()),
            ListTile(leading: const Icon(Icons.palette), title: const Text('Canvas background color (apply)'), onTap: () {
              Navigator.of(ctx).pop();
              _settings.setCanvasBackgroundMode(CanvasBackgroundMode.custom);
              _settings.setCanvasBackgroundColor(const Color(0xFF0F1724));
            }),
            ListTile(leading: const Icon(Icons.import_export), title: const Text('Import from device'), onTap: () {
              Navigator.of(ctx).pop();
              _importFromDevice();
            }),
            ListTile(leading: const Icon(Icons.photo_library), title: const Text('Import from previous project (gallery)'), onTap: () {
              Navigator.of(ctx).pop();
              _importFromPreviousProject();
            }),
            ListTile(leading: const Icon(Icons.close), title: const Text('Close'), onTap: () => Navigator.of(ctx).pop()),
          ]),
        );
      },
    );
  }

  Future<void> _importFromDevice() async {
    setState(() {
      final name = 'File_${_objects.length + 1}';
      _objects.add(name);
      _selectedObject = name;
    });
    _pushHistory('import:device');
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imported from device (simulated)')));
  }

  Future<void> _importFromPreviousProject() async {
    setState(() {
      final name = 'Prev_${_objects.length + 1}';
      _objects.add(name);
      _selectedObject = name;
    });
    _pushHistory('import:previous');
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imported from previous project (simulated)')));
  }

  Widget _buildViewport() {
    final bgColor = (_settings.canvasBgMode.value == CanvasBackgroundMode.custom)
        ? _settings.canvasBgColor.value
        : (_settings.canvasBgMode.value == CanvasBackgroundMode.dark ? const Color(0xFF0F1724) : Colors.white);
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)),
        ),
        if (_settings.showGrid.value || _gridVisible) CustomPaint(painter: _GridPainter(), size: Size.infinite),
        if (_settings.showRulers.value) Positioned.fill(child: CustomPaint(painter: _RulerPainter(), size: Size.infinite)),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 140, height: 110, decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(6)), child: const Center(child: Icon(Icons.crop_square, size: 64, color: Colors.white70))),
            const SizedBox(height: 8),
            Text(_selectedObject ?? 'No selection', style: const TextStyle(color: Colors.white70)),
          ]),
        ),
        Positioned(right: 12, top: 60, child: _buildRightToolStrip()),
        Positioned(left: 12, top: 60, child: _miniObjectList()),
        if (_settings.showMeasurements.value && _selectedObject != null)
          Positioned(right: 12, bottom: 120, child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)), child: Text('Selected: $_selectedObject', style: const TextStyle(color: Colors.white)))),
      ],
    );
  }

  Widget _miniObjectList() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        const Icon(Icons.cloud_queue, color: Colors.white70, size: 16),
        const SizedBox(width: 8),
        Text('${_objects.length} object(s)', style: const TextStyle(color: Colors.white70)),
        const SizedBox(width: 8),
        if (_objects.isNotEmpty)
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              dropdownColor: Colors.grey[900],
              value: _selectedObject ?? _objects.last,
              items: _objects.map((o) => DropdownMenuItem(value: o, child: Text(o, style: const TextStyle(color: Colors.white)))).toList(),
              onChanged: (v) => setState(() => _selectedObject = v),
            ),
          ),
      ]),
    );
  }

  // Bottom tray (scrollable horizontally to avoid overflow).
  Widget _buildBottomTray() {
    // A list of action tiles to display in the tray.
    final tiles = <Widget>[
      _trayButton(icon: Icons.open_with, label: 'Move', onTap: () => _setTool(Tool.move)),
      _trayButton(icon: Icons.rotate_right, label: 'Rotate', onTap: () => _setTool(Tool.rotate)),
      _trayButton(icon: Icons.scale, label: 'Scale', onTap: () => _setTool(Tool.scale)),
      _trayButton(icon: Icons.blur_circular, label: 'Subdivide', onTap: () {
        _setTool(Tool.subdivide);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Subdivision applied (simulated)')));
      }),
      _trayButton(icon: Icons.radio_button_checked, label: _cameraMode.name, onTap: _toggleCameraMode),
      _trayButton(icon: Icons.select_all, label: 'Select', onTap: _openSelectionSettings),
      _trayButton(icon: Icons.delete_forever, label: 'Delete', onTap: _deleteSelected),
      _trayButton(icon: Icons.more_horiz, label: 'More', onTap: _openMoreObjectOptions),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      color: Colors.black87,
      child: SizedBox(
        height: 84,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemBuilder: (_, i) => tiles[i],
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemCount: tiles.length,
        ),
      ),
    );
  }

  Widget _trayButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return SizedBox(
      width: 140,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.grey.shade800,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 20), const SizedBox(width: 8), Flexible(child: Text(label, overflow: TextOverflow.ellipsis))]),
      ),
    );
  }

  void _setTool(Tool t) {
    setState(() => _activeTool = t);
    _pushHistory('tool:${t.name}');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tool: ${t.name}')));
  }

  Future<void> _openSelectionSettings() async {
    final choice = await showDialog<SelectionMode>(
      context: context,
      builder: (ctx) {
        return SimpleDialog(
          title: const Text('Selection mode'),
          children: [
            SimpleDialogOption(child: const Text('Single select'), onPressed: () => Navigator.of(ctx).pop(SelectionMode.single)),
            SimpleDialogOption(child: const Text('Multi select'), onPressed: () => Navigator.of(ctx).pop(SelectionMode.multi)),
            SimpleDialogOption(child: const Text('Box select'), onPressed: () => Navigator.of(ctx).pop(SelectionMode.box)),
            SimpleDialogOption(child: const Text('Lasso select'), onPressed: () => Navigator.of(ctx).pop(SelectionMode.lasso)),
          ],
        );
      },
    );

    if (choice != null) setState(() => _selectionMode = choice);
  }

  void _openMoreObjectOptions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final isSelected = _selectedObject != null;
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Object Tools')),
            ListTile(leading: const Icon(Icons.content_copy), title: const Text('Duplicate'), onTap: () {
              if (!isSelected) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No object selected')));
                return;
              }
              final copyName = '${_selectedObject!} copy';
              setState(() => _objects.add(copyName));
              _pushHistory('duplicate:$_selectedObject');
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Duplicated $_selectedObject')));
            }),
            ListTile(leading: const Icon(Icons.flip), title: const Text('Mirror'), onTap: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mirror applied (simulated)')));
              _pushHistory('mirror');
            }),
            ListTile(leading: const Icon(Icons.build), title: const Text('Apply modifiers'), onTap: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Modifiers applied (simulated)')));
              _pushHistory('apply_modifiers');
            }),
            ListTile(leading: const Icon(Icons.file_upload), title: const Text('Import 3D model'), onTap: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Import dialog (not implemented)')));
            }),
            ListTile(leading: const Icon(Icons.close), title: const Text('Close'), onTap: () => Navigator.of(ctx).pop()),
          ]),
        );
      },
    );
  }

  void _toggleCameraMode() {
    setState(() {
      _cameraMode = CameraMode.values[(_cameraMode.index + 1) % CameraMode.values.length];
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Camera: ${_cameraMode.name}')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      body: Column(children: [
        _buildTopToolbar(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: _buildViewport()),
          ),
        ),
        // Bottom: scrollable tray that avoids overflow and matches requested appearance.
        _buildBottomTray(),
      ]),
    );
  }
}

/// Simple grid painter used in the viewport placeholder.
class _GridPainter extends CustomPainter {
  final Paint _line = Paint()..color = Colors.white12..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    const double step = 24;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _line);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _line);
    }

    final center = Offset(size.width / 2, size.height / 2);
    final red = Paint()..color = Colors.red.withOpacity(0.25);
    final green = Paint()..color = Colors.green.withOpacity(0.25);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), red);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), green);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Simple ruler painter for top and left rulers (used when showRulers=true).
class _RulerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rulerH = 28.0;
    final rulerW = 28.0;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, rulerH), Paint()..color = Colors.black54);
    canvas.drawRect(Rect.fromLTWH(0, 0, rulerW, size.height), Paint()..color = Colors.black54);

    const step = 48.0;
    final tickPaint = Paint()..color = Colors.white24..strokeWidth = 1.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, rulerH), Offset(x, rulerH - 8), tickPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(rulerW, y), Offset(rulerW - 8, y), tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}