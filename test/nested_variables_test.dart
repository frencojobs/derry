import 'package:derry/error.dart';
import 'package:derry/src/utils/variables.dart';
import 'package:derry/src/utils/scripts_registry.dart';
import 'package:derry/utils.dart';
import 'package:test/test.dart';

void main() {
  group('Nested Variables', () {
    late Variables variables;
    late JsonMap testMap;

    setUp(() {
      testMap = {
        'definitions': {
          'global_var': 'global_value',
        },
        'level1': {
          'definitions': {
            'level1_var': 'level1_value',
          },
          'script1': 'echo \${global_var}',
          'level2': {
            'definitions': {
              'level2_var': 'level2_value',
            },
            'script2': 'echo \${level1_var} \${level2_var}',
          },
        },
        'another': {
          'script': 'echo \${global_var} \${level1_var} \${level2_var}',
        },
      };
      variables = Variables(testMap);
    });

    test('should extract variables from all levels', () {
      expect(variables.variables['global_var'], equals('global_value'));
      expect(variables.variables['level1_var'], equals('level1_value'));
      expect(variables.variables['level2_var'], equals('level2_value'));
    });

    test('should substitute variables correctly from any level', () {
      expect(
        variables.substitute('echo \${global_var}'),
        equals('echo global_value'),
      );

      expect(
        variables.substitute('echo \${level1_var}'),
        equals('echo level1_value'),
      );

      expect(
        variables.substitute('echo \${level2_var}'),
        equals('echo level2_value'),
      );

      expect(
        variables.substitute('echo \${global_var} \${level1_var} \${level2_var}'),
        equals('echo global_value level1_value level2_value'),
      );
    });
  });

  group('ScriptsRegistry with Nested Variables', () {
    late ScriptsRegistry registry;
    late JsonMap testMap;

    setUp(() {
      testMap = {
        'definitions': {
          'global_var': 'global_value',
        },
        'level1': {
          'definitions': {
            'level1_var': 'level1_value',
          },
          'script1': 'echo \${global_var}',
          'level2': {
            'definitions': {
              'level2_var': 'level2_value',
            },
            'script2': 'echo \${level1_var} \${level2_var}',
          },
        },
        'another': {
          'script': 'echo \${global_var} \${level1_var} \${level2_var}',
        },
      };
      registry = ScriptsRegistry(testMap);
    });

    test('should handle variable substitution in nested scripts', () {
      final definition1 = registry.getDefinition('level1 script1');
      expect(
        definition1.scripts.first,
        equals('echo global_value'),
      );

      final definition2 = registry.getDefinition('level1 level2 script2');
      expect(
        definition2.scripts.first,
        equals('echo level1_value level2_value'),
      );

      final definition3 = registry.getDefinition('another script');
      expect(
        definition3.scripts.first,
        equals('echo global_value level1_value level2_value'),
      );
    });

    test('should handle flattened script paths', () {
      expect(ScriptsRegistry.flattenedScriptPaths.containsKey('script1'), isTrue);
      expect(ScriptsRegistry.flattenedScriptPaths.containsKey('script2'), isTrue);
      expect(ScriptsRegistry.flattenedScriptPaths.containsKey('script'), isTrue);

      expect(ScriptsRegistry.flattenedScriptPaths['script1'], equals('level1 script1'));
      expect(ScriptsRegistry.flattenedScriptPaths['script2'], equals('level1 level2 script2'));
      expect(ScriptsRegistry.flattenedScriptPaths['script'], equals('another script'));
    });
  });
} 