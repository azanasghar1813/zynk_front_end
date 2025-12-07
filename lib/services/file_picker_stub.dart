// Minimal stub used only for web builds so the app can compile there.
// On IO platforms the real `package:file_picker/file_picker.dart` will be imported instead.
class FilePicker {
  static final platform = _StubPlatform();
}

class _StubPlatform {
  Future<FilePickerResult?> pickFiles({dynamic type, List<String>? allowedExtensions, bool? withData}) async {
    // Web stub: no local picking available via this stub.
    return null;
  }
}

class FilePickerResult {
  final List<PlatformFile> files;
  FilePickerResult({this.files = const []});
}

class PlatformFile {
  final String? name;
  final String? path;
  final List<int>? bytes;
  PlatformFile({this.name, this.path, this.bytes});
}

class FileType {
  static const custom = 'custom';
}