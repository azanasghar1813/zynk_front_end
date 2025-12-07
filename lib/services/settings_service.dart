// SettingsService - extended to include notifications + reset defaults functionality.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CanvasBackgroundMode { light, dark, transparent, custom }

class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  // Keys
  static const _kTheme = 'settings_theme'; // 'dark' | 'light'
  static const _kLanguage = 'settings_language';
  static const _kFontScale = 'settings_font_scale';

  // Canvas / Workspace
  static const _kShowGrid = 'settings_show_grid';
  static const _kSnapGrid = 'settings_snap_grid';
  static const _kSnapEdges = 'settings_snap_edges';
  static const _kSnapCenters = 'settings_snap_centers';
  static const _kCanvasBgMode = 'settings_canvas_bg_mode';
  static const _kCanvasBgColor = 'settings_canvas_bg_color';
  static const _kShowRulers = 'settings_show_rulers';
  static const _kShowMeasurements = 'settings_show_measurements';

  // Import / Export
  static const _kExportFormats = 'settings_export_formats';
  static const _kImportDevice = 'settings_import_device';
  static const _kImportCloud = 'settings_import_cloud';
  static const _kImportProject = 'settings_import_project';

  // Notifications
  static const _kNotifyUpdates = 'settings_notify_updates';
  static const _kNotifyTutorials = 'settings_notify_tutorials';
  static const _kNotifyCloud = 'settings_notify_cloud';

  // Notifiers
  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);
  final ValueNotifier<String> language = ValueNotifier('English');
  final ValueNotifier<double> fontScale = ValueNotifier(1.0);

  final ValueNotifier<bool> showGrid = ValueNotifier(true);
  final ValueNotifier<bool> snapGrid = ValueNotifier(true);
  final ValueNotifier<bool> snapEdges = ValueNotifier(false);
  final ValueNotifier<bool> snapCenters = ValueNotifier(false);
  final ValueNotifier<CanvasBackgroundMode> canvasBgMode =
  ValueNotifier(CanvasBackgroundMode.dark);
  final ValueNotifier<Color> canvasBgColor = ValueNotifier(const Color(0xFF0F1724));
  final ValueNotifier<bool> showRulers = ValueNotifier(false);
  final ValueNotifier<bool> showMeasurements = ValueNotifier(false);

  final ValueNotifier<List<String>> exportFormats =
  ValueNotifier<List<String>>(['PNG', 'JPG', 'GLB']);
  final ValueNotifier<bool> importFromDevice = ValueNotifier(true);
  final ValueNotifier<bool> importFromCloud = ValueNotifier(false);
  final ValueNotifier<bool> importFromProject = ValueNotifier(true);

  // Notifications
  final ValueNotifier<bool> notifyUpdates = ValueNotifier(true);
  final ValueNotifier<bool> notifyTutorials = ValueNotifier(true);
  final ValueNotifier<bool> notifyCloud = ValueNotifier(true);

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    // General
    final t = _prefs.getString(_kTheme) ?? 'dark';
    themeMode.value = t == 'light' ? ThemeMode.light : ThemeMode.dark;
    language.value = _prefs.getString(_kLanguage) ?? 'English';
    fontScale.value = _prefs.getDouble(_kFontScale) ?? 1.0;

    // Canvas
    showGrid.value = _prefs.getBool(_kShowGrid) ?? true;
    snapGrid.value = _prefs.getBool(_kSnapGrid) ?? true;
    snapEdges.value = _prefs.getBool(_kSnapEdges) ?? false;
    snapCenters.value = _prefs.getBool(_kSnapCenters) ?? false;
    canvasBgMode.value =
    CanvasBackgroundMode.values[_prefs.getInt(_kCanvasBgMode) ?? 1];
    final colInt = _prefs.getInt(_kCanvasBgColor) ?? const Color(0xFF0F1724).value;
    canvasBgColor.value = Color(colInt);
    showRulers.value = _prefs.getBool(_kShowRulers) ?? false;
    showMeasurements.value = _prefs.getBool(_kShowMeasurements) ?? false;

    // Import/Export
    final formatsCsv = _prefs.getString(_kExportFormats) ?? 'PNG,JPG,GLB';
    exportFormats.value =
        formatsCsv.split(',').where((s) => s.isNotEmpty).toList();
    importFromDevice.value = _prefs.getBool(_kImportDevice) ?? true;
    importFromCloud.value = _prefs.getBool(_kImportCloud) ?? false;
    importFromProject.value = _prefs.getBool(_kImportProject) ?? true;

    // Notifications
    notifyUpdates.value = _prefs.getBool(_kNotifyUpdates) ?? true;
    notifyTutorials.value = _prefs.getBool(_kNotifyTutorials) ?? true;
    notifyCloud.value = _prefs.getBool(_kNotifyCloud) ?? true;
  }

  // General setters
  Future<void> setTheme(ThemeMode mode) async {
    themeMode.value = mode;
    await _prefs.setString(_kTheme, mode == ThemeMode.light ? 'light' : 'dark');
  }

  Future<void> setLanguage(String lang) async {
    language.value = lang;
    await _prefs.setString(_kLanguage, lang);
  }

  Future<void> setFontScale(double scale) async {
    fontScale.value = scale;
    await _prefs.setDouble(_kFontScale, scale);
  }

  // Canvas setters
  Future<void> setShowGrid(bool v) async {
    showGrid.value = v;
    await _prefs.setBool(_kShowGrid, v);
  }

  Future<void> setSnapGrid(bool v) async {
    snapGrid.value = v;
    await _prefs.setBool(_kSnapGrid, v);
  }

  Future<void> setSnapEdges(bool v) async {
    snapEdges.value = v;
    await _prefs.setBool(_kSnapEdges, v);
  }

  Future<void> setSnapCenters(bool v) async {
    snapCenters.value = v;
    await _prefs.setBool(_kSnapCenters, v);
  }

  Future<void> setCanvasBackgroundMode(CanvasBackgroundMode mode) async {
    canvasBgMode.value = mode;
    await _prefs.setInt(_kCanvasBgMode, mode.index);
  }

  Future<void> setCanvasBackgroundColor(Color color) async {
    canvasBgColor.value = color;
    await _prefs.setInt(_kCanvasBgColor, color.value);
  }

  Future<void> setShowRulers(bool v) async {
    showRulers.value = v;
    await _prefs.setBool(_kShowRulers, v);
  }

  Future<void> setShowMeasurements(bool v) async {
    showMeasurements.value = v;
    await _prefs.setBool(_kShowMeasurements, v);
  }

  // Import/Export setters
  Future<void> setExportFormats(List<String> formats) async {
    exportFormats.value = List.from(formats);
    await _prefs.setString(_kExportFormats, formats.join(','));
  }

  Future<void> setImportFromDevice(bool v) async {
    importFromDevice.value = v;
    await _prefs.setBool(_kImportDevice, v);
  }

  Future<void> setImportFromCloud(bool v) async {
    importFromCloud.value = v;
    await _prefs.setBool(_kImportCloud, v);
  }

  Future<void> setImportFromProject(bool v) async {
    importFromProject.value = v;
    await _prefs.setBool(_kImportProject, v);
  }

  // Notifications
  Future<void> setNotifyUpdates(bool v) async {
    notifyUpdates.value = v;
    await _prefs.setBool(_kNotifyUpdates, v);
  }

  Future<void> setNotifyTutorials(bool v) async {
    notifyTutorials.value = v;
    await _prefs.setBool(_kNotifyTutorials, v);
  }

  Future<void> setNotifyCloud(bool v) async {
    notifyCloud.value = v;
    await _prefs.setBool(_kNotifyCloud, v);
  }

  Future<void> toggleExportFormat(String fmt, bool enabled) async {
    final list = List<String>.from(exportFormats.value);
    if (enabled) {
      if (!list.contains(fmt)) list.add(fmt);
    } else {
      list.remove(fmt);
    }
    await setExportFormats(list);
  }

  // Reset all settings to defaults
  Future<void> resetToDefaults() async {
    // Remove keys from prefs and reset ValueNotifiers
    await _prefs.remove(_kTheme);
    await _prefs.remove(_kLanguage);
    await _prefs.remove(_kFontScale);

    await _prefs.remove(_kShowGrid);
    await _prefs.remove(_kSnapGrid);
    await _prefs.remove(_kSnapEdges);
    await _prefs.remove(_kSnapCenters);
    await _prefs.remove(_kCanvasBgMode);
    await _prefs.remove(_kCanvasBgColor);
    await _prefs.remove(_kShowRulers);
    await _prefs.remove(_kShowMeasurements);

    await _prefs.remove(_kExportFormats);
    await _prefs.remove(_kImportDevice);
    await _prefs.remove(_kImportCloud);
    await _prefs.remove(_kImportProject);

    await _prefs.remove(_kNotifyUpdates);
    await _prefs.remove(_kNotifyTutorials);
    await _prefs.remove(_kNotifyCloud);

    // re-init values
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

    exportFormats.value = ['PNG', 'JPG', 'GLB'];
    importFromDevice.value = true;
    importFromCloud.value = false;
    importFromProject.value = true;

    notifyUpdates.value = true;
    notifyTutorials.value = true;
    notifyCloud.value = true;
  }
}