import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tactile_kit/src/cli/cli_runner.dart';
import 'package:tactile_kit/src/cli/recipes.dart';

void main() {
  late Directory tempDir;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('tactile_kit_cli_test_');
    out = StringBuffer();
    err = StringBuffer();
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  int run(List<String> args) => runTactileCli(
        args,
        workingDirectory: tempDir,
        out: out,
        err: err,
      );

  File recipeFile(String directory, TactileRecipe recipe) =>
      File('${tempDir.path}/$directory/${recipe.fileName}');

  group('help and list', () {
    test('no args prints usage and exits 0', () {
      expect(run(<String>[]), 0);
      expect(out.toString(), contains('Usage:'));
      expect(out.toString(), contains('dart run tactile_kit add'));
      expect(err.toString(), isEmpty);
    });

    test('help exits 0', () {
      expect(run(<String>['--help']), 0);
      expect(out.toString(), contains('tactile_kit'));
      expect(err.toString(), isEmpty);
    });

    test('list prints every recipe and exits 0', () {
      expect(run(<String>['list']), 0);
      final output = out.toString();
      for (final recipe in tactileRecipes) {
        expect(output, contains(recipe.name));
        expect(output, contains(recipe.fileName));
        expect(output, contains(recipe.description));
      }
      expect(err.toString(), isEmpty);
    });
  });

  group('add', () {
    test('add keycap_button creates the file with the expected class', () {
      final recipe = tactileRecipeNamed('keycap_button')!;
      expect(run(<String>['add', 'keycap_button']), 0);

      final file = recipeFile('lib/ui/tactile', recipe);
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), contains('class TactileKeycapButton'));
      expect(out.toString(), contains(recipe.fileName));
      expect(err.toString(), isEmpty);
    });

    test('duplicate add without --force fails and does not overwrite', () {
      final recipe = tactileRecipeNamed('keycap_button')!;
      final file = recipeFile('lib/ui/tactile', recipe);

      expect(run(<String>['add', 'keycap_button']), 0);
      file.writeAsStringSync('// edited by the user\n');

      out.clear();
      err.clear();
      expect(run(<String>['add', 'keycap_button']), isNot(0));
      expect(file.readAsStringSync(), '// edited by the user\n');
      expect(err.toString(), contains('already exists'));
      expect(err.toString(), contains('--force'));
    });

    test('duplicate add with --force overwrites cleanly', () {
      final recipe = tactileRecipeNamed('keycap_button')!;
      final file = recipeFile('lib/ui/tactile', recipe);

      expect(run(<String>['add', 'keycap_button']), 0);
      file.writeAsStringSync('// edited by the user\n');

      out.clear();
      err.clear();
      expect(run(<String>['add', 'keycap_button', '--force']), 0);
      expect(file.readAsStringSync(), contains('class TactileKeycapButton'));
      expect(err.toString(), isEmpty);
    });

    test('partial conflict writes no files and exits non-zero', () {
      final keycap = tactileRecipeNamed('keycap_button')!;
      final holdPay = tactileRecipeNamed('hold_pay_pill')!;
      final holdFile = recipeFile('lib/ui/tactile', holdPay);
      holdFile.parent.createSync(recursive: true);
      holdFile.writeAsStringSync('// existing file\n');

      expect(
        run(<String>['add', 'keycap_button', 'hold_pay_pill']),
        isNot(0),
      );

      expect(recipeFile('lib/ui/tactile', keycap).existsSync(), isFalse);
      expect(holdFile.readAsStringSync(), '// existing file\n');
      expect(err.toString(), contains(holdPay.fileName));
    });

    test('add --all --dir lib/custom writes all recipes', () {
      expect(run(<String>['add', '--all', '--dir', 'lib/custom']), 0);
      for (final recipe in tactileRecipes) {
        expect(recipeFile('lib/custom', recipe).existsSync(), isTrue);
      }
      expect(err.toString(), isEmpty);
    });

    test('--dir outside the working directory is rejected', () {
      expect(
        run(<String>['add', 'keycap_button', '--dir', '../escape']),
        isNot(0),
      );
      expect(err.toString(), contains('outside the working directory'));
    });

    test('unknown recipe exits non-zero', () {
      expect(run(<String>['add', 'not_a_recipe']), isNot(0));
      expect(err.toString(), contains('not_a_recipe'));
    });

    test('add without recipes or --all exits non-zero', () {
      expect(run(<String>['add']), isNot(0));
      expect(err.toString(), contains('No recipes specified'));
    });
  });

  group('unknown commands', () {
    test('unknown command exits non-zero', () {
      expect(run(<String>['frobnicate']), isNot(0));
      expect(err.toString(), contains('frobnicate'));
    });
  });
}
