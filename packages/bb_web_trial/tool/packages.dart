// What `flutter` and the kit are to code compiled for the web.
import 'dart:convert';
import 'dart:io';

/// The packages of the kit, whose web parts a build knows.
const kit = ['bb_tokens', 'bb_ui', 'bb_mascots'];

/// Their lib folders below [repo], by name.
Map<String, String> kitPackages(String repo) => {
  for (final name in kit) name: '$repo/packages/$name/lib',
};

/// Writes the package config of [folder]: `flutter` is the stand-in of
/// [repo]'s bb_web_core, and each of [copied] is the folder of its name.
void writePackages(String folder, String repo, Iterable<String> copied) {
  Map<String, String> package(String name, String at, [String lib = './']) => {
    'name': name,
    'rootUri': Directory(at).absolute.uri.toString(),
    'packageUri': lib,
    'languageVersion': '3.13',
  };
  File('$folder/.dart_tool/package_config.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          package('flutter', '$repo/packages/bb_web_core/flutter'),
          package('bb_web_core', '$repo/packages/bb_web_core', 'lib/'),
          package('clock', '$repo/packages/bb_web_core/stand-ins/clock'),
          for (final name in copied) package(name, '$folder/$name'),
        ],
      }),
    );
}
