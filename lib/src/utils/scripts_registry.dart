import 'package:derry/bindings.dart' as bindings;
import 'package:derry/error.dart' show DerryError, ErrorCode;
import 'package:derry/src/utils/json_map.dart';
import 'package:derry/utils.dart'
    show
        Definition,
        JsonMap,
        JsonMapExtension,
        Reference,
        aliasesDefinitionKey,
        referencePrefix,
        scriptsDefinitionKey;

/// Join a list of [String] with Space as delimiter.
String _joinStrings(List<String> list) => list.map((s) => s.trim()).join(' ');

/// A class that holds scripts and provides utilities
/// to work with them.
class ScriptsRegistry {
  /// A map of scripts retrieved from `pubspec.yaml`.
  static JsonMap? scripts;

  /// Constructs a [ScriptsRegistry] from a [JsonMap].
  ScriptsRegistry(JsonMap scriptsMap) {
    scripts ??= scriptsMap;
  }

  /// A list of all possible paths,
  /// used as a mean of memoization.
  static List<String>? paths;

  /// Returns all valid paths to access values from the scripts map.
  List<String> getPaths() {
    return paths ??= scripts!.getPaths();
  }

  /// Previous search results,
  /// used as a mean of memoization.
  static Map<String, dynamic> searchResults = {};

  /// Searches for a given path in the scripts map.
  dynamic lookup(String path) {
    return searchResults[path] ??= scripts!.lookup(path);
  }

  /// Previously serialized definitions,
  /// used as a mean of memoization.
  static Map<String, Definition> serializedDefinitions = {};

  /// Get a serialized [Definition] for a script string if it exists.
  /// This function will throw errors if the script is not defined
  /// or if the script is not valid.
  Definition getDefinition(String scriptString) {
    if (!serializedDefinitions.containsKey(scriptString)) {
      final scriptFound = lookup(scriptString);

      /// for when script is not defined at all
      if (scriptFound == null) {
        throw DerryError(
          type: ErrorCode.scriptNotDefined,
          body: {
            'script': scriptString,
            'suggestions': getPaths(),
          },
        );
      }

      // for when script is not a type we want
      if (scriptFound is! Map &&
          scriptFound is! List &&
          scriptFound is! String) {
        throw DerryError(
          type: ErrorCode.invalidScript,
          body: {'script': scriptString},
        );
      }

      // for when script is a map
      if (scriptFound is Map) {
        final scripts = scriptFound[scriptsDefinitionKey];
        final validity =
            scripts != null && (scripts is List || scripts is String);

        if (!validity) {
          throw DerryError(
            type: ErrorCode.invalidScript,
            body: {'script': scriptString, 'paths': getPaths()},
          );
        }
      }

      serializedDefinitions[scriptString] = Definition.from(scriptFound);
    }

    return serializedDefinitions[scriptString]!;
  }

  /// Previously constructed references,
  /// used as a mean of memoization.
  static Map<String, Reference> references = {};

  /// Compute [Reference] parts from a script string.
  Reference getReference(String scriptString) {
    return references[scriptString] ??= Reference.from(scriptString);
  }

  /// Lazily-built map of alias → canonical script path.
  static Map<String, String>? aliasMap;

  /// Builds a flat alias → canonical path map by recursively scanning [map].
  Map<String, String> _collectAliases(JsonMap map, String prefix) {
    final result = <String, String>{};
    final metaPattern = RegExp(r'^\(\w+\)$');

    for (final key in map.keys) {
      if (metaPattern.hasMatch(key)) continue;

      final fullPath = prefix.isEmpty ? key : '$prefix $key';
      final value = map[key];

      if (value is Map) {
        final jsonValue = value is JsonMap ? value : value.toJsonMap();
        final raw = jsonValue[aliasesDefinitionKey];
        if (raw != null) {
          final aliasList = raw is List
              ? raw.map((e) => e.toString()).toList()
              : [raw.toString()];
          for (final alias in aliasList) {
            final aliasPath = prefix.isEmpty ? alias : '$prefix $alias';
            result[aliasPath] = fullPath;
          }
        }
        result.addAll(_collectAliases(jsonValue, fullPath));
      }
    }
    return result;
  }

  /// Returns the alias map, building it lazily on first call.
  Map<String, String> getAliasMap() {
    return aliasMap ??= _collectAliases(scripts!, '');
  }

  /// Returns the canonical script path for [script], resolving aliases.
  String _resolveAlias(String script) {
    return getAliasMap()[script] ?? script;
  }

  /// Runs a script from the scripts map if it exists.
  Future<int> runScript(String script, {String extra = ''}) async {
    final canonical = _resolveAlias(script);

    final preScript = lookup('pre$canonical');
    if (preScript != null) await _runScript('pre$canonical');

    final exitCode = await _runScript(canonical, extra: extra);

    final postScript = lookup('post$canonical');
    if (postScript != null) await _runScript('post$canonical');

    return exitCode;
  }

  Future<int> _runScript(String scriptString, {String extra = ''}) async {
    final definition = getDefinition(scriptString);
    var exitCode = 0;

    for (final script in definition.scripts) {
      if (script.startsWith(referencePrefix)) {
        final ref = getReference(script);
        exitCode = await runScript(
          ref.script,
          extra: _joinStrings([ref.extra, extra]),
        );
      } else {
        // replace all \$ with $, they are not valid references
        final normalizedScript =
            script.replaceAll('\\$referencePrefix', referencePrefix);
        exitCode =
            await bindings.runScript(_joinStrings([normalizedScript, extra]));
      }
    }

    return exitCode;
  }
}
