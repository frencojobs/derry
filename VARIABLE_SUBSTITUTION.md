# Enhanced Variable Substitution in Derry

This document describes the enhanced variable substitution features implemented in the Derry package.

## Enhanced Features

### 1. Variable Definitions at Any Level

Variables can now be defined at any level of your YAML configuration file using the `definitions` key, making your scripts more modular and organized.

Previously, variables could only be defined at the root level of your configuration file. Now, you can define variables at any nesting level, and they will be accessible throughout the entire configuration file.

### 2. Flattened Script Paths

Scripts can now be executed using just their name, without having to specify the full path. This makes running nested scripts much more convenient.

If you have a script defined at `run.local`, you can now run it with either:
- `derry run local` (the traditional way)
- `derry local` (the new shorthand way)

## Usage Examples

### Variable Substitution

You can define variables at any level of your configuration:

```yaml
# Root level variables
definitions:
  global_var: global_value

run:
  # Variables inside a section
  definitions:
    run_var: run_value
  script1: echo ${global_var}
  
  nested:
    # Variables inside a nested section
    definitions:
      nested_var: nested_value
    script2: echo ${global_var} ${run_var} ${nested_var}
```

Variables are collected from all levels and can be used anywhere in the configuration. This allows for more organized and modular script definitions.

### Flattened Script Paths

With the flattened script paths feature, you can run nested scripts directly by their name:

```yaml
setup:
  android: flutter pub get && flutter build apk
  ios: flutter pub get && flutter build ios

build:
  android:
    dev: flutter build apk --flavor dev
    prod: flutter build apk --flavor prod
  ios:
    dev: flutter build ios --flavor dev
    prod: flutter build ios --flavor prod
```

You can run these scripts using either the full path or just the script name:

```bash
# Traditional ways
derry run setup android
derry run build android dev

# New shorthand ways
derry android
derry dev
```

If there are multiple scripts with the same name at different nesting levels, Derry will choose the one with the fewest nesting levels.

## Technical Implementation

### Variable Collection

Variables are collected recursively from all levels of the YAML structure. The `Variables` class scans the entire configuration file for any `definitions` sections and collects all variables into a single map.

### Variable Substitution

Variables are substituted during the initialization of the `ScriptsRegistry` class. The substitution is applied recursively to all strings and lists in the YAML structure.

### Flattened Script Paths

During initialization, the `ScriptsRegistry` class builds a map of script names to their full paths. This allows scripts to be accessed directly by their name, without having to specify the full path.

To avoid conflicts between variables and scripts, paths that start with "definitions" are ignored when building the flattened script paths.

## Best Practices

1. **Avoid duplicate variable names** - If variables with the same name are defined at different levels, the last one processed will be used. Be careful with variable naming to avoid unexpected substitutions.

2. **Avoid duplicate script names** - If multiple scripts have the same name at different nesting levels, Derry will choose one based on nesting depth. To avoid confusion, give your scripts unique names or use full paths for clarity.

3. **Organize your variables logically** - Define variables close to where they're used to make your configuration more maintainable.

4. **Use variables for repeated values** - Using variables for configuration values that are used in multiple places makes your scripts more maintainable and less error-prone. 