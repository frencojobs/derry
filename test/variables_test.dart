import 'package:derry/error.dart';
import 'package:derry/src/utils/variables.dart';
import 'package:derry/utils.dart';
import 'package:test/test.dart';

void main() {
  group('Variables', () {
    late Variables variables;
    late JsonMap testMap;

    setUp(() {
      testMap = {
        'definitions': {
          'local': '--dart-define-from-file=environments/local.json',
          'local_android': '--dart-define-from-file=environments/local_android.json',
          'develop': '--dart-define-from-file=environments/develop.json',
          'staging': '--dart-define-from-file=environments/staging.json',
          'production': '--dart-define-from-file=environments/production.json',
        },
        'run': {
          'local': 'flutter run \${local}',
          'local_android': 'flutter run \${local_android}',
          'dev': 'flutter run \${develop}',
          'staging': 'flutter run \${staging}',
          'prod': 'flutter run \${production}',
        }
      };
      variables = Variables(testMap);
    });

    test('should substitute variables correctly', () {
      expect(
        variables.substitute('flutter run \${local}'),
        equals('flutter run --dart-define-from-file=environments/local.json'),
      );

      expect(
        variables.substitute('flutter run \${local_android}'),
        equals('flutter run --dart-define-from-file=environments/local_android.json'),
      );
    });

    test('should throw error for undefined variables', () {
      expect(
        () => variables.substitute('flutter run \${undefined}'),
        throwsA(isA<DerryError>()),
      );
    });

    test('should not modify strings without variables', () {
      expect(
        variables.substitute('flutter run'),
        equals('flutter run'),
      );
    });
  });

  group('ScriptsRegistry with Variables', () {
    late ScriptsRegistry registry;

    setUp(() {
      final testMap = {
        'definitions': {
          'local': '--dart-define-from-file=environments/local.json',
          'local_android': '--dart-define-from-file=environments/local_android.json',
        },
        'run': {
          'local': 'flutter run \${local}',
          'local_android': 'flutter run \${local_android}',
        }
      };
      registry = ScriptsRegistry(testMap);
    });

    test('should handle variable substitution in scripts', () {
      final definition = registry.getDefinition('run local');
      expect(
        definition.scripts.first,
        equals('flutter run --dart-define-from-file=environments/local.json'),
      );
    });
  });
} 