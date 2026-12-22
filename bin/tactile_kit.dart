import 'dart:io';

import 'package:tactile_kit/src/cli/cli_runner.dart';

/// Entrypoint for `dart run tactile_kit`.
void main(List<String> args) {
  exitCode = runTactileCli(args);
}
