// Where the page is written, the files are those of the built site.
import 'dart:io';
import 'dart:typed_data';

/// The folder the built site's files are in, with its slash.
var assetRoot = '';

/// Which files the script reads; only it needs their names.
void registerAssets(List<String> files) {}

const rootBundle = AssetBundle._();

class AssetBundle {
  const AssetBundle._();
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File('$assetRoot$key').readAsBytesSync());
}
