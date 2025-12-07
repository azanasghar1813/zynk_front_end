import 'package:flutter/material.dart';

enum CameraMode { orbit, free, firstPerson }
enum SelectionMode { single, multi, box, lasso }
enum Tool { none, move, rotate, scale, subdivide }

class NewProjectScreen extends StatefulWidget {
  const NewProjectScreen({super.key});

  @override
  State<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends State<NewProjectScreen> {
  // Simulated scene state
  final List<String> _objects = ['Cube']; // simple object list; starts with a default cube
  String? _selectedObject; // name of selected object
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];

  // UI state
  bool _gridVisible = true;
  bool _grabMode = false;
  bool _zoomActive = false;
  CameraMode _cameraMode = CameraMode.orbit;
  SelectionMode _selectionMode = SelectionMode.single;
  Tool _activeTool = Tool.none;
  bool _isSaving = false;

  // Project name (editable)
  String _projectName = 'Untitled Project';

  // Helpers to simulate edit actions and history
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

  Future<void> _saveFile() async {
    // Show save options sheet
    final format = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Save project'), subtitle: const Text('Choose export format')),
            ListTile(
              leading: const Icon(Icons.insert_drive_file),
              title: const Text('OBJ (.obj)'),
              onTap: () => Navigator.of(ctx).pop('obj'),
            ),
            ListTile(
              leading: const Icon(Icons.file_copy),
              title: const Text('FBX (.fbx)'),
              onTap: () => Navigator.of(ctx).pop('fbx'),
            ),
            ListTile(
              leading: const Icon(Icons.save_as),
              title: const Text('Blend-like (.blend)'),
              onTap: () => Navigator.of(ctx).pop('blend'),
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(ctx).pop(null),
            ),
          ]),
        );
      },
    );

    if (format == null) return;

    setState(() => _isSaving = true);
    _pushHistory('save:$format');

    // Simulate saving delay
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved as .$format')));
  }

  void _newFile() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Project'),
        content: const Text('Create a new empty project? Unsaved changes will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _objects.clear();
                _objects.add('Cube'); // reset default cube
                _selectedObject = null;
                _undoStack.clear();
                _redoStack.clear();
                _activeTool = Tool.none;
                _projectName = 'Untitled Project';
              });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('New project created')));
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddObjectPanel() async {
    final primitive = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Add Object'), subtitle: const Text('Choose a primitive to add')),
            ListTile(leading: const Icon(Icons.crop_square), title: const Text('Cube'), onTap: () => Navigator.of(ctx).pop('Cube')),
            ListTile(leading: const Icon(Icons.circle_outlined), title: const Text('Sphere'), onTap: () => Navigator.of(ctx).pop('Sphere')),
            ListTile(leading: const Icon(Icons.adjust), title: const Text('Cylinder'), onTap: () => Navigator.of(ctx).pop('Cylinder')),
            ListTile(leading: const Icon(Icons.change_history), title: const Text('Cone'), onTap: () => Navigator.of(ctx).pop('Cone')),
            ListTile(leading: const Icon(Icons.crop_landscape), title: const Text('Plane'), onTap: () => Navigator.of(ctx).pop('Plane')),
            ListTile(leading: const Icon(Icons.blur_circular), title: const Text('Torus'), onTap: () => Navigator.of(ctx).pop('Torus')),
            ListTile(leading: const Icon(Icons.close), title: const Text('Cancel'), onTap: () => Navigator.of(ctx).pop(null)),
          ]),
        );
      },
    );

    if (primitive == null) return;
    setState(() {
      final name = '$primitive ${_objects.length + 1}';
      _objects.add(name);
      _selectedObject = name;
      _pushHistory('add:$name');
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $primitive')));
  }

  void _toggleGrid() {
    setState(() => _gridVisible = !_gridVisible);
  }

  void _toggleGrabMode() {
    setState(() => _grabMode = !_grabMode);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_grabMode ? 'Grab / Pan enabled' : 'Grab / Pan disabled')));
  }

  void _toggleZoom() {
    setState(() => _zoomActive = !_zoomActive);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_zoomActive ? 'Zoom active' : 'Zoom deactivated')));
  }

  Future<void> _openMoreViewportOptions() async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Viewport / Camera'), subtitle: const Text('Advanced options')),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Camera settings'),
              onTap: () => Navigator.of(ctx).pop(),
            ),
            ListTile(
              leading: const Icon(Icons.palette),
              title: const Text('Rendering / Shader options'),
              onTap: () => Navigator.of(ctx).pop(),
            ),
            ListTile(
              leading: const Icon(Icons.layers),
              title: const Text('Scene settings'),
              onTap: () => Navigator.of(ctx).pop(),
            ),
            ListTile(leading: const Icon(Icons.close), title: const Text('Close'), onTap: () => Navigator.of(ctx).pop()),
          ]),
        );
      },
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

    if (choice != null) {
      setState(() => _selectionMode = choice);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Selection: ${choice.name}')));
    }
  }

  Future<void> _openMoreObjectOptions() async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('Object Tools')),
            ListTile(leading: const Icon(Icons.content_copy), title: const Text('Duplicate'), onTap: () {
              if (_selectedObject == null) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No object selected')));
                return;
              }
              final copyName = '$_selectedObject copy';
              setState(() {
                _objects.add(copyName);
                _pushHistory('duplicate:$_selectedObject');
              });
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

  Future<void> _deleteSelected() async {
    if (_selectedObject == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No object selected')));
      return;
    }
    final obj = _selectedObject!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete object'),
        content: Text('Delete $obj? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        _objects.remove(obj);
        _pushHistory('delete:$obj');
        _selectedObject = _objects.isNotEmpty ? _objects.last : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Deleted $obj')));
    }
  }

  void _resetCamera() {
    setState(() => _cameraMode = CameraMode.orbit);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Camera reset')));
  }

  void _toggleCameraMode() {
    setState(() {
      _cameraMode = CameraMode.values[(_cameraMode.index + 1) % CameraMode.values.length];
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Camera: ${_cameraMode.name}')));
  }

  Future<void> _renameProject() async {
    final ctrl = TextEditingController(text: _projectName);
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Rename project'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(labelText: 'Project name'),
            autofocus: true,
          ),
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
            // Left three-dot (can open extra options)
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => showModalBottomSheet(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(leading: const Icon(Icons.settings), title: const Text('Project settings'), onTap: () => Navigator.of(ctx).pop()),
                    ListTile(leading: const Icon(Icons.info_outline), title: const Text('Scene info'), onTap: () => Navigator.of(ctx).pop()),
                    ListTile(leading: const Icon(Icons.close), title: const Text('Close'), onTap: () => Navigator.of(ctx).pop()),
                  ]),
                ),
              ),
            ),

            // Project name in the center (tap to rename)
            Expanded(
              child: GestureDetector(
                onTap: _renameProject,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _projectName,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap to rename',
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),

            IconButton(
              tooltip: 'Save',
              icon: const Icon(Icons.save),
              onPressed: _isSaving ? null : _saveFile,
            ),
            IconButton(
              tooltip: 'New',
              icon: const Icon(Icons.note_add_outlined),
              onPressed: _newFile,
            ),
            // Removed floating Add Object button; adding object action will be in the right tool strip
            IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo),
              onPressed: _undo,
            ),
            IconButton(
              tooltip: 'Redo',
              icon: const Icon(Icons.redo),
              onPressed: _redo,
            ),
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
          child: CircleAvatar(
            radius: 22,
            backgroundColor: bg ?? Colors.black87,
            child: Icon(icon, color: Colors.white),
          ),
        ),
      );
    }

    // We moved the Add Object control here (top of the strip) per your request.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        circ(Icons.add_box_outlined, _openAddObjectPanel, bg: Colors.green.shade700), // Add object icon
        circ(Icons.pan_tool, _toggleGrabMode),
        circ(Icons.grid_on, _toggleGrid),
        circ(Icons.search, _toggleZoom),
        circ(Icons.more_horiz, _openMoreViewportOptions),
      ],
    );
  }

  Widget _buildViewport() {
    // Fake 3D viewport: grid + centered box + small gizmo/selection marker
    return Stack(
      children: [
        // background & grid (approximation)
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [Colors.grey.shade900, Colors.black87], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        if (_gridVisible)
          CustomPaint(
            painter: _GridPainter(),
            size: Size.infinite,
          ),
        // center object placeholder
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // simple 3D-like cube placeholder
              Container(
                width: 140,
                height: 110,
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 3))],
                ),
                child: const Center(child: Icon(Icons.crop_square, size: 64, color: Colors.white70)),
              ),
              const SizedBox(height: 8),
              Text(_selectedObject ?? 'No selection', style: const TextStyle(color: Colors.white70)),
            ],
          ),
        ),
        // right tool strip positioned
        Positioned(
          right: 12,
          top: 60,
          child: _buildRightToolStrip(),
        ),
        // object count / mini list on the top-left
        Positioned(
          left: 12,
          top: 60,
          child: Container(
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
          ),
        ),

        // optional overlay saver spinner
        if (_isSaving)
          Positioned.fill(
            child: Container(
              color: Colors.black38,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomActionPanel() {
    Widget tile({required Widget child, required VoidCallback onTap}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey.shade800,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: onTap,
            child: child,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      decoration: BoxDecoration(color: Colors.black87, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Move / Rotate / Scale / Subdivide
          Row(children: [
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.open_with), SizedBox(width: 8), Text('Move')]), onTap: () => _setTool(Tool.move)),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.rotate_right), SizedBox(width: 8), Text('Rotate')]), onTap: () => _setTool(Tool.rotate)),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.grid_on), SizedBox(width: 8), Text('Scale')]), onTap: () => _setTool(Tool.scale)),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.circle), SizedBox(width: 8), Text('Subdivide')]), onTap: () {
              _setTool(Tool.subdivide);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Subdivision applied (simulated)')));
            }),
          ]),
          const SizedBox(height: 10),
          // Row 2: Camera mode / Select / Delete / More
          Row(children: [
            tile(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.radio_button_checked), const SizedBox(width: 8), Text(_cameraMode.name)]),
              onTap: _toggleCameraMode,
            ),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.select_all), SizedBox(width: 8), Text('Select')]), onTap: _openSelectionSettings),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.delete_forever), SizedBox(width: 8), Text('Delete')]), onTap: _deleteSelected),
            tile(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.more_horiz), SizedBox(width: 8), Text('More')]), onTap: _openMoreObjectOptions),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Screen layout: top toolbar + viewport + bottom action panel
    return Scaffold(
      backgroundColor: Colors.grey[900],
      body: Column(
        children: [
          _buildTopToolbar(),
          // viewport area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _buildViewport(),
              ),
            ),
          ),
          // bottom action panel
          _buildBottomActionPanel(),
        ],
      ),
      // removed floating Add Object button; add object now available in the right tool strip
    );
  }
}

/// Simple grid painter used in the viewport placeholder.
class _GridPainter extends CustomPainter {
  final Paint _line = Paint()
    ..color = Colors.white12
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    const double step = 24;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _line);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _line);
    }

    // draw center axes
    final center = Offset(size.width / 2, size.height / 2);
    final red = Paint()..color = Colors.red.withOpacity(0.25);
    final green = Paint()..color = Colors.green.withOpacity(0.25);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), red);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), green);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}