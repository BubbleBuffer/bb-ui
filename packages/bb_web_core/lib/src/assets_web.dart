// In the browser a file is fetched from the site. The build names files by
// their content, so a script says which ones it may ask for, each written out
// for the build to rename.
import 'dart:js_interop';
import 'dart:typed_data';

var assetRoot = '';

final _files = <String>[];
void registerAssets(List<String> files) => _files.addAll(files);

/// [file] without the fingerprint before its ending.
String _plain(String file) {
  final dot = file.lastIndexOf('.');
  final before = file.lastIndexOf('.', dot - 1);
  return dot - before == 13
      ? '${file.substring(0, before)}${file.substring(dot)}'
      : file;
}

@JS('fetch')
external JSPromise<_Response> _fetch(String url);

extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

const rootBundle = AssetBundle._();

class AssetBundle {
  const AssetBundle._();
  Future<ByteData> load(String key) async {
    final file = _files.firstWhere(
      (file) => _plain(file) == key,
      orElse: () => key,
    );
    final response = await _fetch(file).toDart;
    if (!response.ok) throw StateError('No file $file');
    return (await response.arrayBuffer().toDart).toDart.asByteData();
  }
}
