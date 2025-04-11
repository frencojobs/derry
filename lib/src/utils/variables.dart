import 'package:derry/error.dart' show DerryError, ErrorCode;
import 'package:derry/utils.dart' show JsonMap;

/// Key used to define variables in YAML
const String variablesDefinitionKey = 'definitions';

/// A class that handles variable substitution in scripts.
/// 
/// Allows for variables to be defined at any level of the YAML structure
/// and used throughout the entire configuration, regardless of the nesting level.
class Variables {
  /// Internal variables map that stores all collected variables
  final JsonMap _variables = {};

  /// Constructs a [Variables] instance from a [JsonMap].
  /// 
  /// Recursively extracts variables from all levels of the YAML structure.
  Variables(JsonMap scriptsMap) {
    _extractVariablesRecursively(scriptsMap);
  }

  /// Recursively extracts variables from all levels of the YAML structure.
  /// 
  /// This allows variable definitions to be placed at any level of the YAML 
  /// and still be accessible globally throughout the configuration.
  void _extractVariablesRecursively(JsonMap map) {
    for (final entry in map.entries) {
      if (entry.key == variablesDefinitionKey && entry.value is JsonMap) {
        _variables.addAll(entry.value as JsonMap);
      } else if (entry.value is JsonMap) {
        _extractVariablesRecursively(entry.value as JsonMap);
      }
    }
  }

  /// Substitutes variables in a script string.
  /// 
  /// Variables are defined using the `${variable_name}` syntax.
  /// If a variable is not defined, throws a [DerryError].
  String substitute(String script) {
    if (!script.contains('\${')) {
      return script;
    }

    var result = script;
    final regex = RegExp(r'\${([^}]+)}');
    final matches = regex.allMatches(script);

    for (final match in matches) {
      final variableName = match.group(1)!;
      final value = _variables[variableName];

      if (value == null) {
        throw DerryError(
          type: ErrorCode.variableNotDefined,
          body: {'variable': variableName},
        );
      }

      result = result.replaceAll('\${$variableName}', value.toString());
    }

    return result;
  }

  /// Get all defined variables
  /// 
  /// Returns an unmodifiable copy of the variables map.
  JsonMap get variables => Map.unmodifiable(_variables);
}