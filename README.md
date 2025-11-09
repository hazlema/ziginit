# ziginit

A project initialization tool for Zig that helps you quickly create configured workspaces with templates.

## Features

- **Interactive Template Selection**: Choose from multiple project templates interactively
- **Pre-configured Templates**: 
  - `basic` - Basic Zig project with no dependencies
  - `raylib` - Zig project with Raylib game development library
  - `cli` - Command-line application with argument parsing
- **Automatic Dependency Installation**: Dependencies are fetched and configured automatically
- **VS Code Integration**: Generates `.vscode` configuration with build tasks, debugging, and settings
- **Name Validation**: Prevents use of reserved words in project names

## Installation

### Quick Install (Linux/macOS)

To install to `~/.local/bin`:

```bash
./install.sh
```

This will:
1. Build the project
2. Install to `~/.local/bin/ziginit`
3. Copy templates alongside the executable

If `~/.local/bin` is not in your PATH, add it:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

### Custom Install Location (Linux/macOS)

```bash
./install.sh --prefix /usr/local/bin
```

### Quick Install (Windows)

To install to `%USERPROFILE%\.local\bin`:

```powershell
.\install.ps1
```

### Custom Install Location (Windows)

```powershell
.\install.ps1 -Prefix "C:\Program Files\ziginit"
```

### Manual Installation

```bash
# Build the project
zig build

# Copy executable and templates to your desired location
cp zig-out/bin/ziginit /path/to/bin/
cp zig-out/bin/templates.json /path/to/bin/
cp -r zig-out/bin/templates /path/to/bin/
```

**Important**: The `templates.json` and `templates/` directory must be in the same directory as the `ziginit` executable.

## Usage

### Interactive Mode (Recommended)

Simply omit the `--template` flag and you'll be prompted to select a template:

```bash
ziginit --dir myproject --name myapp
```

Output:
```
Available templates:

  1) basic      - Basic Zig project with no dependencies
  2) raylib     - Zig project with Raylib game development library
  3) cli        - Command-line application with argument parsing

Select a template (1-3): 
```

### Direct Template Selection

Specify the template directly:

```bash
ziginit --dir myproject --name myapp --template raylib
```

### Options

- `--dir, -d` (required): Root directory for the project
- `--name, -n` (required): Name of the application
- `--template, -t` (optional): Template to use (basic, raylib, cli)
- `--no-vscode`: Skip VS Code configuration generation

### Examples

Create a basic project:
```bash
ziginit -d ~/projects/myapp -n myapp -t basic
```

Create a Raylib game project:
```bash
ziginit -d ~/projects/mygame -n mygame -t raylib
```

Create a CLI tool without VS Code config:
```bash
ziginit -d ~/projects/mytool -n mytool -t cli --no-vscode
```

## What Gets Created

When you create a project, ziginit will:

1. Create the project directory (if it doesn't exist)
2. Run `zig init` to create the basic project structure
3. Install template-specific dependencies via `zig fetch`
4. Copy template files (main.zig, build.zig if provided)
5. Generate VS Code configuration (unless `--no-vscode` is used)
   - `.vscode/tasks.json` - Build, run, and test tasks
   - `.vscode/settings.json` - Zig paths and format-on-save
   - `.vscode/launch.json` - Debug configuration

## Adding Custom Templates

Templates are defined in `templates.json` in the same directory as the executable.

Example template definition:
```json
{
  "mytemplate": {
    "description": "My custom Zig template",
    "deps": [
      {
        "name": "my_dependency",
        "url": "git+https://github.com/user/repo?ref=main"
      }
    ],
    "copy": [
      {
        "src": "templates/mytemplate/main.zig",
        "dest": "src/main.zig"
      },
      {
        "src": "templates/mytemplate/build.zig",
        "dest": "build.zig"
      }
    ]
  }
}
```

Template files support variable substitution:
- `{{APP_NAME}}` - Replaced with the application name

## Requirements

- Zig 0.16.0-dev or later
- Git (for fetching dependencies)
- LLDB (optional, for debugging support)
- ZLS (optional, for better IDE support)

## Development

### Building

```bash
zig build
```

### Running Locally

```bash
zig build run -- --dir test-project --name testapp
```

### Project Structure

```
ziginit/
├── src/
│   └── main.zig          # Main application code
├── templates/            # Template files
│   ├── basic/
│   ├── raylib/
│   │   ├── main.zig
│   │   └── build.zig
│   └── cli/
│       ├── main.zig
│       └── build.zig
├── templates.json        # Template definitions
├── build.zig            # Build configuration
├── build.zig.zon        # Dependencies
├── install.sh           # Installation script (Linux/macOS)
├── install.ps1          # Installation script (Windows)
└── README.md            # This file
```

## License

This project is open source.
