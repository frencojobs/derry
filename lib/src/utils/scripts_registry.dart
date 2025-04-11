import 'package:derry/bindings.dart' as bindings;
import 'package:derry/error.dart' show DerryError, ErrorCode;
import 'package:derry/src/utils/variables.dart'
    show Variables, variablesDefinitionKey;
import 'package:derry/utils.dart'
    show
        Definition,
        JsonMap,
        JsonMapExtension,
        Reference,
        referencePrefix,
        scriptsDefinitionKey;

/// Join a list of [String] with Space as delimiter.
String _joinStrings(List<String> list) => list.map((s) => s.trim()).join(' ');

/// A class that holds scripts and provides utilities to work with them.
class ScriptsRegistry {
  /// A map of scripts retrieved from `pubspec.yaml`.
  static JsonMap? scripts;

  /// Variables instance for substitution
  static Variables? variables;

  /// Map of flattened script names to their full paths.
  /// 
  /// This allows scripts to be called directly by their name, without having to specify 
  /// the full path (e.g., `derry local` instead of `derry run local`).
  static Map<String, String> flattenedScriptPaths = {};

  /// Constructs a [ScriptsRegistry] from a [JsonMap].
  ScriptsRegistry(JsonMap scriptsMap) {
    if (scripts == null) {
      // Initialize variables with the entire scripts map
      variables = Variables(scriptsMap);

      // Apply variable substitution recursively
      scripts = _substituteVariablesRecursively(scriptsMap);
      
      // Build flattened script paths for easier access
      _buildFlattenedScriptPaths();
    }
  }

  /// Builds a map of flattened script names to their full paths.
  /// 
  /// This creates shortcuts to access nested scripts directly by their name.
  /// For example, a script defined as `run: { local: ... }` can be accessed 
  /// as `local` instead of `run local`.
  /// 
  /// Paths that start with "definitions" are ignored to avoid conflicts
  /// between variable definitions and actual scripts.
  void _buildFlattenedScriptPaths() {
    final paths = getPaths();
    
    for (final path in paths) {
      // Skip any paths that start with "definitions"
      if (path.startsWith('definitions')) {
        continue;
      }
      
      final parts = path.split(' ');
      if (parts.length > 1) {
        // For path like "run local", add a direct mapping for "local" -> "run local"
        final scriptName = parts.last;
        // Only add if it doesn't exist or if the existing one has more segments
        if (!flattenedScriptPaths.containsKey(scriptName) || 
            flattenedScriptPaths[scriptName]!.split(' ').length > parts.length) {
          flattenedScriptPaths[scriptName] = path;
        }
      }
    }
  }

  /// Applies variable substitution recursively in the scripts map.
  /// 
  /// This processes all strings and lists in the YAML structure, substituting any
  /// variables found with their corresponding values from the definitions.
  JsonMap _substituteVariablesRecursively(JsonMap scriptsMap) {
    final result = <String, dynamic>{};

    scriptsMap.forEach((key, value) {
      if (key == variablesDefinitionKey) {
        // Keep variable definitions intact
        result[key] = value;
      } else if (value is String) {
        // Substitute variables in strings
        result[key] = variables!.substitute(value);
      } else if (value is List) {
        // Substitute variables in list elements
        result[key] = value.map((item) {
          if (item is String) {
            return variables!.substitute(item);
          }
          return item;
        }).toList();
      } else if (value is Map) {
        // Process maps recursively
        result[key] = _substituteVariablesRecursively(value as JsonMap);
      } else {
        // Keep other types intact
        result[key] = value;
      }
    });

    return result;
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
  /// 
  /// First tries to find the script directly, then checks if it's 
  /// a flattened script name (shortened path) if not found directly.
  dynamic lookup(String path) {
    // Try to find the script directly
    final directResult = searchResults[path] ??= scripts!.lookup(path);
    
    // If the script was not found directly, check if it's a flattened script name
    if (directResult == null && flattenedScriptPaths.containsKey(path)) {
      final fullPath = flattenedScriptPaths[path]!;
      return searchResults[fullPath] ??= scripts!.lookup(fullPath);
    }
    
    return directResult;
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

  /// Runs a script from the scripts map if it exists.
  /// 
  /// If the script is a flattened name, gets the full path first.
  /// Also handles pre- and post-scripts if they exist.
  Future<int> runScript(String script, {String extra = ''}) async {
    // If the script is a flattened name, get its full path
    final actualScript = flattenedScriptPaths[script] ?? script;
    
    final preScript = lookup('pre$actualScript');
    if (preScript != null) await _runScript('pre$actualScript');

    final exitCode = _runScript(actualScript, extra: extra);

    final postScript = lookup('post$actualScript');
    if (postScript != null) await _runScript('post$actualScript');

    return exitCode;
  }

  /// Executes a script.
  /// Variables have already been substituted during ScriptsRegistry construction.
  Future<int> _runScript(String script, {String extra = ''}) async {
    final definition = getDefinition(script);
    final scripts = definition.scripts;
    
    for (final script in scripts) {
      if (script.startsWith(referencePrefix)) {
        final ref = getReference(script);
        await runScript(
          ref.script,
          extra: _joinStrings([ref.extra, extra]),
        );
      } else {
        // replace all \$ with $, they are not valid references
        final normalizedScript =
            script.replaceAll('\\$referencePrefix', referencePrefix);
        final scriptWithExtra = _joinStrings([normalizedScript, extra]);
        
        await bindings.runScript(scriptWithExtra);
      }
    }

    return 0;
  }
}
