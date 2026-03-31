import 'package:equatable/equatable.dart';

/// Key used to define script description.
const String descriptionDefinitionKey = '(description)';

/// Key used to define scripts.
const String scriptsDefinitionKey = '(scripts)';

/// Key used to set the working directory for a script.
const String workdirDefinitionKey = '(workdir)';

/// Parses a list from yaml input.
///
/// Can accept a `List` or a `String`.
List<String> _toStringList(dynamic input) {
  if (input is List) return input.toList().map((e) => e.toString()).toList();
  return [input as String];
}

/// A typical script definition.
///
/// [description] - is a short descriptive message about
/// the script which will be shown when you use `derry ls -d`.
///
/// [scripts] - is a list of commands/scripts to execute.
///
/// [workdir] - optional working directory to run the scripts in.
class Definition extends Equatable {
  @override
  List<Object?> get props => [description, scripts, workdir];

  /// Description message.
  final String? description;

  /// Scripts contained in the definition.
  final List<String> scripts;

  /// Optional working directory for script execution.
  final String? workdir;

  /// Constructs a constant [Defintion] instance.
  const Definition({
    this.description,
    required this.scripts,
    this.workdir,
  });

  /// Creates a [Definition] instance from a [dynamic] input.
  /// The input can be a [Map], [List] or [String].
  factory Definition.from(dynamic input) {
    if (input is Map) {
      final description = input[descriptionDefinitionKey] as String?;
      final scripts = input[scriptsDefinitionKey] as dynamic;
      final workdir = input[workdirDefinitionKey] as String?;

      return Definition(
        description: description,
        scripts: _toStringList(scripts),
        workdir: workdir,
      );
    } else {
      return Definition(scripts: _toStringList(input));
    }
  }
}
