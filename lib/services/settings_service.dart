import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CanvasBackgroundMode { light, dark, transparent, custom }

class SettingsService {
  SettingsService._internal();
  static final SettingsService instance = SettingsService._internal();

  // Notifiers (UI reads .value and can addListener)
  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);
  final ValueNotifier<String> language = ValueNotifier('English');
  final ValueNotifier<double> fontScale = ValueNotifier(1.0);

  final ValueNotifier<bool> showGrid = ValueNotifier(true);
  final ValueNotifier<bool> snapGrid = ValueNotifier(true);
  final ValueNotifier<bool> snapEdges = ValueNotifier(false);
  final ValueNotifier<bool> snapCenters = ValueNotifier(false);

  final ValueNotifier<CanvasBackgroundMode> canvasBgMode = ValueNotifier(CanvasBackgroundMode.dark);
  final ValueNotifier<Color> canvasBgColor = ValueNotifier(const Color(0xFF0F1724));

  final ValueNotifier<bool> showRulers = ValueNotifier(false);
  final ValueNotifier<bool> showMeasurements = ValueNotifier(false);

  final ValueNotifier<List<String>> exportFormats = ValueNotifier(<String>[]);
  final ValueNotifier<bool> importFromDevice = ValueNotifier(true);
  final ValueNotifier<bool> importFromCloud = ValueNotifier(false); // Drive
  final ValueNotifier<bool> importFromProject = ValueNotifier(false);

  final ValueNotifier<bool> notifyUpdates = ValueNotifier(true);
  final ValueNotifier<bool> notifyTutorials = ValueNotifier(true);
  final ValueNotifier<bool> notifyCloud = ValueNotifier(true);

  // Keys
  static const _kTheme = 'settings_theme';
  static const _kLanguage = 'settings_language';
  static const _kFontScale = 'settings_font_scale';
  static const _kShowGrid = 'settings_show_grid';
  static const _kSnapGrid = 'settings_snap_grid';
  static const _kSnapEdges = 'settings_snap_edges';
  static const _kSnapCenters = 'settings_snap_centers';
  static const _kCanvasBgMode = 'settings_canvas_bg_mode';
  static const _kCanvasBgColor = 'settings_canvas_bg_color';
  static const _kShowRulers = 'settings_show_rulers';
  static const _kShowMeasurements = 'settings_show_measurements';
  static const _kExportFormats = 'settings_export_formats';
  static const _kImportDevice = 'settings_import_device';
  static const _kImportCloud = 'settings_import_cloud';
  static const _kImportProject = 'settings_import_project';
  static const _kNotifyUpdates = 'settings_notify_updates';
  static const _kNotifyTutorials = 'settings_notify_tutorials';
  static const _kNotifyCloud = 'settings_notify_cloud';

  // Initialization to load persisted values
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    // theme
    final t = prefs.getString(_kTheme);
    if (t != null) themeMode.value = t == 'light' ? ThemeMode.light : ThemeMode.dark;

    language.value = prefs.getString(_kLanguage) ?? language.value;
    fontScale.value = prefs.getDouble(_kFontScale) ?? fontScale.value;

    showGrid.value = prefs.getBool(_kShowGrid) ?? showGrid.value;
    snapGrid.value = prefs.getBool(_kSnapGrid) ?? snapGrid.value;
    snapEdges.value = prefs.getBool(_kSnapEdges) ?? snapEdges.value;
    snapCenters.value = prefs.getBool(_kSnapCenters) ?? snapCenters.value;

    final bgMode = prefs.getString(_kCanvasBgMode);
    if (bgMode != null) {
      canvasBgMode.value = CanvasBackgroundMode.values.firstWhere((e) => e.toString() == bgMode, orElse: () => canvasBgMode.value);
    }
    final colorInt = prefs.getInt(_kCanvasBgColor);
    if (colorInt != null) canvasBgColor.value = Color(colorInt);

    showRulers.value = prefs.getBool(_kShowRulers) ?? showRulers.value;
    showMeasurements.value = prefs.getBool(_kShowMeasurements) ?? showMeasurements.value;

    final exportJson = prefs.getStringList(_kExportFormats);
    if (exportJson != null) exportFormats.value = List<String>.from(exportJson);

    importFromDevice.value = prefs.getBool(_kImportDevice) ?? importFromDevice.value;
    importFromCloud.value = prefs.getBool(_kImportCloud) ?? importFromCloud.value;
    importFromProject.value = prefs.getBool(_kImportProject) ?? importFromProject.value;

    notifyUpdates.value = prefs.getBool(_kNotifyUpdates) ?? notifyUpdates.value;
    notifyTutorials.value = prefs.getBool(_kNotifyTutorials) ?? notifyTutorials.value;
    notifyCloud.value = prefs.getBool(_kNotifyCloud) ?? notifyCloud.value;
  }

  // Save helpers
  Future<void> _saveBool(String key, bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(key, v);
  }

  Future<void> _saveString(String key, String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, v);
  }

  Future<void> _saveDouble(String key, double v) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(key, v);
  }

  Future<void> _saveInt(String key, int v) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(key, v);
  }

  Future<void> _saveStringList(String key, List<String> v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, v);
  }

  // API used by SettingsScreen
  void setTheme(ThemeMode m) {
    themeMode.value = m;
    _saveString(_kTheme, m == ThemeMode.light ? 'light' : 'dark');
  }

  void setLanguage(String l) {
    language.value = l;
    _saveString(_kLanguage, l);
  }

  void setFontScale(double s) {
    fontScale.value = s;
    _saveDouble(_kFontScale, s);
  }

  void setShowGrid(bool v) {
    showGrid.value = v;
    _saveBool(_kShowGrid, v);
  }

  void setSnapGrid(bool v) {
    snapGrid.value = v;
    _saveBool(_kSnapGrid, v);
  }

  void setSnapEdges(bool v) {
    snapEdges.value = v;
    _saveBool(_kSnapEdges, v);
  }

  void setSnapCenters(bool v) {
    snapCenters.value = v;
    _saveBool(_kSnapCenters, v);
  }

  void setCanvasBackgroundMode(CanvasBackgroundMode m) {
    canvasBgMode.value = m;
    _saveString(_kCanvasBgMode, m.toString());
  }

  Future<void> setCanvasBackgroundColor(Color c) async {
    canvasBgColor.value = c;
    await _saveInt(_kCanvasBgColor, c.value);
  }

  void setShowRulers(bool v) {
    showRulers.value = v;
    _saveBool(_kShowRulers, v);
  }

  void setShowMeasurements(bool v) {
    showMeasurements.value = v;
    _saveBool(_kShowMeasurements, v);
  }

  void toggleExportFormat(String fmt, bool enabled) {
    final list = List<String>.from(exportFormats.value);
    if (enabled) {
      if (!list.contains(fmt)) list.add(fmt);
    } else {
      list.remove(fmt);
    }
    exportFormats.value = list;
    _saveStringList(_kExportFormats, list);
  }

  void setImportFromDevice(bool v) {
    importFromDevice.value = v;
    _saveBool(_kImportDevice, v);
  }

  void setImportFromCloud(bool v) {
    importFromCloud.value = v;
    _saveBool(_kImportCloud, v);
  }

  void setImportFromProject(bool v) {
    importFromProject.value = v;
    _saveBool(_kImportProject, v);
  }

  void setNotifyUpdates(bool v) {
    notifyUpdates.value = v;
    _saveBool(_kNotifyUpdates, v);
  }

  void setNotifyTutorials(bool v) {
    notifyTutorials.value = v;
    _saveBool(_kNotifyTutorials, v);
  }

  void setNotifyCloud(bool v) {
    notifyCloud.value = v;
    _saveBool(_kNotifyCloud, v);
  }

  Future<void> resetToDefaults() async {
    // Reset in-memory
    themeMode.value = ThemeMode.dark;
    language.value = 'English';
    fontScale.value = 1.0;

    showGrid.value = true;
    snapGrid.value = true;
    snapEdges.value = false;
    snapCenters.value = false;

    canvasBgMode.value = CanvasBackgroundMode.dark;
    canvasBgColor.value = const Color(0xFF0F1724);

    showRulers.value = false;
    showMeasurements.value = false;

    exportFormats.value = <String>['OBJ'];
    importFromDevice.value = true;
    importFromCloud.value = false;
    importFromProject.value = false;

    notifyUpdates.value = true;
    notifyTutorials.value = true;
    notifyCloud.value = true;

    // Persist defaults
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTheme);
    await prefs.remove(_kLanguage);
    await prefs.remove(_kFontScale);
    await prefs.remove(_kShowGrid);
    await prefs.remove(_kSnapGrid);
    await prefs.remove(_kSnapEdges);
    await prefs.remove(_kSnapCenters);
    await prefs.remove(_kCanvasBgMode);
    await prefs.remove(_kCanvasBgColor);
    await prefs.remove(_kShowRulers);
    await prefs.remove(_kShowMeasurements);
    await prefs.remove(_kExportFormats);
    await prefs.remove(_kImportDevice);
    await prefs.remove(_kImportCloud);
    await prefs.remove(_kImportProject);
    await prefs.remove(_kNotifyUpdates);
    await prefs.remove(_kNotifyTutorials);
    await prefs.remove(_kNotifyCloud);
  }
}