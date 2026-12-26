// dart run bb_lints:platform_check <app> [--exceptions <file>]
//                                  [--previous <file>] [--update]
//
// Fails when an app imports dart:io, dart:ffi or a plugin outside its platform
// folder, unless its exceptions file lists the import. See the README.

import 'dart:io';

import 'package:bb_lints/platform_check.dart';

void main(List<String> args) => exitCode = runPlatformCheck(args, stdout);
