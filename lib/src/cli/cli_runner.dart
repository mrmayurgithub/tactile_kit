/// Pure-Dart implementation of the `tactile_kit` copy-paste recipe CLI.
///
/// This file must not import `package:flutter/...`: `dart run tactile_kit`
/// executes on the Dart VM, where `dart:ui` does not exist.
library;

import 'dart:io';

import 'recipes.dart';

/// Default directory (relative to the working directory) that recipes are
/// written into.
const String _defaultTargetDir = 'lib/ui/tactile';

/// Exit code used for usage errors (unknown command, recipe, or option).
const int _usageExitCode = 64;

/// Exit code used when existing files would be overwritten.
const int _conflictExitCode = 1;

/// Runs the `tactile_kit` recipe CLI and returns a process exit code.
///
/// [workingDirectory] defaults to [Directory.current], and [out] / [err]
/// default to [stdout] / [stderr]. Both are injectable so the CLI can be
/// exercised in unit tests without spawning a process.
int runTactileCli(
  List<String> args, {
  Directory? workingDirectory,
  StringSink? out,
  StringSink? err,
}) {
  final outSink = out ?? stdout;
  final errSink = err ?? stderr;
  final base = (workingDirectory ?? Directory.current).absolute;

  if (args.isEmpty) {
    _writeUsage(outSink);
    return 0;
  }

  final command = args.first;
  final rest = args.sublist(1);

  switch (command) {
    case 'help':
    case '-h':
    case '--help':
      _writeUsage(outSink);
      return 0;
    case 'list':
      _writeRecipeList(outSink);
      return 0;
    case 'add':
      return _runAdd(rest, base: base, out: outSink, err: errSink);
    default:
      errSink.writeln('Unknown command: $command');
      errSink.writeln('Run `dart run tactile_kit --help` for usage.');
      return _usageExitCode;
  }
}

int _runAdd(
  List<String> args, {
  required Directory base,
  required StringSink out,
  required StringSink err,
}) {
  var dir = _defaultTargetDir;
  var force = false;
  var all = false;
  final names = <String>[];

  for (var index = 0; index < args.length; index++) {
    final arg = args[index];
    if (arg == '--all') {
      all = true;
    } else if (arg == '--force' || arg == '-f') {
      force = true;
    } else if (arg == '--dir') {
      if (index + 1 >= args.length) {
        err.writeln('Missing value for --dir.');
        return _usageExitCode;
      }
      dir = args[++index];
    } else if (arg.startsWith('--dir=')) {
      dir = arg.substring('--dir='.length);
    } else if (arg == '-h' || arg == '--help') {
      _writeUsage(out);
      return 0;
    } else if (arg.startsWith('-')) {
      err.writeln('Unknown option: $arg');
      return _usageExitCode;
    } else {
      names.add(arg);
    }
  }

  if (dir.trim().isEmpty) {
    err.writeln('The target directory cannot be empty.');
    return _usageExitCode;
  }

  final selected = <TactileRecipe>[];
  if (all) {
    selected.addAll(tactileRecipes);
  } else {
    if (names.isEmpty) {
      err.writeln('No recipes specified.');
      err.writeln('Use `add <recipe...>` or `add --all`.');
      return _usageExitCode;
    }
    for (final name in names) {
      final recipe = tactileRecipeNamed(name);
      if (recipe == null) {
        err.writeln('Unknown recipe: $name');
        err.writeln('Available recipes: ${_recipeNames()}');
        return _usageExitCode;
      }
      if (!selected.contains(recipe)) {
        selected.add(recipe);
      }
    }
  }

  final targetPath = _resolveTarget(base.path, dir);
  if (targetPath == null) {
    err.writeln(
      'Refusing to write outside the working directory: $dir',
    );
    return _usageExitCode;
  }

  if (!force) {
    final conflicts = <String>[];
    for (final recipe in selected) {
      if (File(_join(targetPath, recipe.fileName)).existsSync()) {
        conflicts.add(recipe.fileName);
      }
    }
    if (conflicts.isNotEmpty) {
      for (final fileName in conflicts) {
        err.writeln(
          '  skipped  ${_join(targetPath, fileName)} (already exists)',
        );
      }
      err.writeln(
        'Refusing to overwrite ${conflicts.length} existing file(s). '
        'Re-run with --force to replace them.',
      );
      return _conflictExitCode;
    }
  }

  final targetDir = Directory(targetPath);
  try {
    targetDir.createSync(recursive: true);
  } on FileSystemException catch (error) {
    err.writeln('Could not create $targetPath: ${error.message}');
    return _conflictExitCode;
  }

  final written = <String>[];
  for (final recipe in selected) {
    final file = File(_join(targetPath, recipe.fileName));
    try {
      file.writeAsStringSync(recipe.source);
      written.add(recipe.fileName);
    } on FileSystemException catch (error) {
      err.writeln('Could not write ${recipe.fileName}: ${error.message}');
      return _conflictExitCode;
    }
  }

  for (final fileName in written) {
    out.writeln('  created  ${_join(targetPath, fileName)}');
  }
  out.writeln('Added ${written.length} recipe(s) to $targetPath');
  return 0;
}

void _writeUsage(StringSink out) {
  out.writeln('tactile_kit — copy-paste tactile recipes for Flutter');
  out.writeln('');
  out.writeln('Usage:');
  out.writeln('  dart run tactile_kit list');
  out.writeln(
      '  dart run tactile_kit add <recipe...> [--dir <path>] [--force]');
  out.writeln('  dart run tactile_kit add --all [--dir <path>] [--force]');
  out.writeln('');
  out.writeln('Recipes:');
  for (final recipe in tactileRecipes) {
    out.writeln('  ${recipe.name.padRight(16)}${recipe.description}');
  }
  out.writeln('');
  out.writeln('Options:');
  out.writeln(
    '  --dir <path>  Target directory (default: $_defaultTargetDir)',
  );
  out.writeln('  --force, -f   Overwrite existing files');
  out.writeln('  -h, --help    Show this help');
  out.writeln('');
  out.writeln(
    'Recipes are plain Dart files you own and can edit. They import only',
  );
  out.writeln(
    'package:flutter/material.dart and package:tactile_kit/tactile_kit.dart.',
  );
}

void _writeRecipeList(StringSink out) {
  out.writeln('Available recipes (${tactileRecipes.length}):');
  for (final recipe in tactileRecipes) {
    out.writeln('');
    out.writeln('  ${recipe.name}');
    out.writeln('    file:        ${recipe.fileName}');
    out.writeln('    description: ${recipe.description}');
  }
  out.writeln('');
  out.writeln('Add them with: dart run tactile_kit add <recipe...>');
}

String _recipeNames() => tactileRecipes.map((recipe) => recipe.name).join(', ');

/// Resolves [dir] against [basePath], rejecting paths that escape it.
String? _resolveTarget(String basePath, String dir) {
  final joined = _isAbsolute(dir) ? dir : _join(basePath, dir);
  final normalizedBase = _normalize(basePath);
  final normalizedTarget = _normalize(joined);

  if (normalizedTarget == normalizedBase) {
    return normalizedTarget;
  }
  final prefix = normalizedBase.endsWith(Platform.pathSeparator)
      ? normalizedBase
      : '$normalizedBase${Platform.pathSeparator}';
  if (!normalizedTarget.startsWith(prefix)) {
    return null;
  }
  return normalizedTarget;
}

bool _isAbsolute(String path) {
  return path.startsWith('/') ||
      RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path) ||
      path.startsWith(r'\\');
}

String _join(String base, String child) {
  final separator = Platform.pathSeparator;
  final trimmed = base.endsWith(separator)
      ? base.substring(0, base.length - separator.length)
      : base;
  return '$trimmed$separator$child';
}

String _normalize(String path) {
  final windows = Platform.isWindows;
  return Uri.file(path, windows: windows)
      .normalizePath()
      .toFilePath(windows: windows);
}
