const std = @import("std");
const cli = @import("cli");

// Template structures
const Dependency = struct {
    name: []const u8,
    url: []const u8,
};

const CopyFile = struct {
    src: []const u8,
    dest: []const u8,
};

const Template = struct {
    description: []const u8,
    deps: []Dependency,
    copy: []CopyFile,
};

// Define a configuration structure with default values.
var config = struct { rootdir: []u8 = undefined, appname: []u8 = undefined, template: []const u8 = "", no_vscode: bool = false }{};

pub fn main() !void {
    var r = try cli.AppRunner.init(std.heap.page_allocator);

    // Create an App with a command named "short" that takes host and port options.
    const app = cli.App{
        .command = cli.Command{
            .name = "ziginit",
            .options = try r.allocOptions(&.{
                .{
                    .long_name = "dir",
                    .short_alias = 'd',
                    .help = "Root directory of project",
                    .required = true,
                    .value_ref = r.mkRef(&config.rootdir),
                },
                .{
                    .long_name = "name",
                    .short_alias = 'n',
                    .help = "Name of application",
                    .required = true,
                    .value_ref = r.mkRef(&config.appname),
                },
                .{
                    .long_name = "template",
                    .short_alias = 't',
                    .help = "Template to use (basic, raylib, cli, etc.)",
                    .value_ref = r.mkRef(&config.template),
                },
                .{
                    .long_name = "no-vscode",
                    .help = "Do not add the vscode configuration json files",
                    .value_ref = r.mkRef(&config.no_vscode),
                },
            }),
            .target = cli.CommandTarget{
                .action = cli.CommandAction{ .exec = generateInit },
            },
        },
    };
    return r.run(&app);
}

///* ********************************************************************************************************************** *///
fn getExeDir(allocator: std.mem.Allocator) ![]const u8 {
    // Get the path to the current executable
    const exe_path = try std.fs.selfExePathAlloc(allocator);
    defer allocator.free(exe_path);

    // Get the directory containing the executable
    const exe_dir = std.fs.path.dirname(exe_path) orelse {
        std.debug.print("Error: Could not determine executable directory\n", .{});
        std.process.exit(1);
    };

    return try allocator.dupe(u8, exe_dir);
}

///* ********************************************************************************************************************** *///
fn checkAndCreateDirectory() void {
    // Check if directory path is valid and create it if needed
    const cwd = std.fs.cwd();

    // Try to open/access the directory
    var dir = cwd.openDir(config.rootdir, .{}) catch |err| {
        // Directory doesn't exist or we can't access it
        if (err == error.FileNotFound) {
            // Try to create it
            cwd.makePath(config.rootdir) catch |create_err| {
                std.debug.print("Error: Cannot create directory '{s}': {}\n", .{ config.rootdir, create_err });
                std.process.exit(1);
            };
            std.debug.print("Created directory: {s}\n", .{config.rootdir});
            return;
        } else {
            // Some other error (permissions, invalid path, etc.)
            std.debug.print("Error: Cannot access directory '{s}': {}\n", .{ config.rootdir, err });
            std.process.exit(1);
        }
    };

    // Directory exists and we can access it
    dir.close();
    std.debug.print("Using existing directory: {s}\n", .{config.rootdir});
}

///* ********************************************************************************************************************** *///
const TemplateInfo = struct {
    name: []const u8,
    description: []const u8,
};

fn listAvailableTemplates(allocator: std.mem.Allocator) ![]TemplateInfo {
    // Get executable directory and construct path to templates.json
    const exe_dir = try getExeDir(allocator);
    defer allocator.free(exe_dir);

    const templates_path = try std.fs.path.join(allocator, &[_][]const u8{ exe_dir, "templates.json" });
    defer allocator.free(templates_path);

    // Read templates.json file
    const file = try std.fs.cwd().openFile(templates_path, .{});
    defer file.close();

    const file_size = try file.getEndPos();
    const file_content = try allocator.alloc(u8, file_size);
    defer allocator.free(file_content);
    _ = try file.readAll(file_content);

    // Parse JSON
    const parsed = try std.json.parseFromSlice(std.json.Value, allocator, file_content, .{ .allocate = .alloc_always });
    errdefer parsed.deinit();

    const templates = parsed.value.object;
    var template_list = try allocator.alloc(TemplateInfo, templates.count());

    var it = templates.iterator();
    var i: usize = 0;
    while (it.next()) |entry| : (i += 1) {
        const description = entry.value_ptr.object.get("description").?.string;
        template_list[i] = TemplateInfo{
            .name = try allocator.dupe(u8, entry.key_ptr.*),
            .description = try allocator.dupe(u8, description),
        };
    }

    return template_list;
}

///* ********************************************************************************************************************** *///
fn selectTemplateInteractively(allocator: std.mem.Allocator) ![]const u8 {
    std.debug.print("\nAvailable templates:\n\n", .{});

    // Get list of templates
    const templates = try listAvailableTemplates(allocator);
    defer {
        for (templates) |template| {
            allocator.free(template.name);
            allocator.free(template.description);
        }
        allocator.free(templates);
    }

    // Display templates with numbers
    for (templates, 0..) |template, i| {
        std.debug.print("  {d}) {s:<10} - {s}\n", .{ i + 1, template.name, template.description });
    }

    std.debug.print("\nSelect a template (1-{d}): ", .{templates.len});

    // Read user input from stdin
    var buffer: [100]u8 = undefined;
    const bytes_read = try std.posix.read(std.posix.STDIN_FILENO, &buffer);

    if (bytes_read == 0) {
        std.debug.print("Error: No input received\n", .{});
        std.process.exit(1);
    }

    const user_input = buffer[0..bytes_read];

    // Trim whitespace (including newline)
    const trimmed = std.mem.trim(u8, user_input, &std.ascii.whitespace);

    // Parse the number
    const selection = std.fmt.parseInt(usize, trimmed, 10) catch {
        std.debug.print("Error: Invalid selection. Please enter a number.\n", .{});
        std.process.exit(1);
    };

    // Validate range
    if (selection < 1 or selection > templates.len) {
        std.debug.print("Error: Selection out of range. Please select 1-{d}\n", .{templates.len});
        std.process.exit(1);
    }

    // Return the selected template name (duplicate it so it persists)
    return try allocator.dupe(u8, templates[selection - 1].name);
}

///* ********************************************************************************************************************** *///
fn loadTemplate(allocator: std.mem.Allocator, template_name: []const u8) !Template {
    // Get executable directory and construct path to templates.json
    const exe_dir = try getExeDir(allocator);
    defer allocator.free(exe_dir);

    const templates_path = try std.fs.path.join(allocator, &[_][]const u8{ exe_dir, "templates.json" });
    defer allocator.free(templates_path);

    // Read templates.json file
    const file = try std.fs.cwd().openFile(templates_path, .{});
    defer file.close();

    const file_size = try file.getEndPos();
    const file_content = try allocator.alloc(u8, file_size);
    errdefer allocator.free(file_content);
    _ = try file.readAll(file_content);

    // Parse JSON (use .allocate_always to copy strings)
    const parsed = try std.json.parseFromSlice(std.json.Value, allocator, file_content, .{ .allocate = .alloc_always });
    errdefer parsed.deinit();

    // We can now free the file content since strings are copied
    allocator.free(file_content);

    // Find the requested template
    const templates = parsed.value.object;
    const template_obj = templates.get(template_name) orelse {
        std.debug.print("Error: Template '{s}' not found in templates.json\n", .{template_name});
        std.debug.print("Available templates: ", .{});
        var it = templates.iterator();
        var first = true;
        while (it.next()) |entry| {
            if (!first) std.debug.print(", ", .{});
            std.debug.print("{s}", .{entry.key_ptr.*});
            first = false;
        }
        std.debug.print("\n", .{});
        parsed.deinit();
        std.process.exit(1);
    };

    // Parse description (strings are already allocated by JSON parser)
    const description = template_obj.object.get("description").?.string;

    // Parse deps array
    const deps_array = template_obj.object.get("deps").?.array;
    var deps = try allocator.alloc(Dependency, deps_array.items.len);
    for (deps_array.items, 0..) |dep_obj, i| {
        deps[i] = Dependency{
            .name = dep_obj.object.get("name").?.string,
            .url = dep_obj.object.get("url").?.string,
        };
    }

    // Parse copy array
    const copy_array = template_obj.object.get("copy").?.array;
    var copy = try allocator.alloc(CopyFile, copy_array.items.len);
    for (copy_array.items, 0..) |copy_obj, i| {
        copy[i] = CopyFile{
            .src = copy_obj.object.get("src").?.string,
            .dest = copy_obj.object.get("dest").?.string,
        };
    }

    // Note: We don't call parsed.deinit() because Template references the parsed strings
    // This is intentional - the strings live as long as the program

    return Template{
        .description = description,
        .deps = deps,
        .copy = copy,
    };
}

///* ********************************************************************************************************************** *///
fn checkApplicationName() void {
    // Validate: Check for reserved words in app name
    const reserved_words = [_][]const u8{ "test", "std", "main", "root", "build", "zig" };

    for (reserved_words) |word| {
        if (std.mem.eql(u8, config.appname, word) or
            std.mem.indexOf(u8, config.appname, word) != null)
        {
            std.debug.print("Error: Application name cannot contain the reserved word '{s}'\n", .{word});
            std.process.exit(1);
        }
    }

    std.log.debug("Directory: {s}, Application: {s}, No-vscode: {}", .{ config.rootdir, config.appname, config.no_vscode });
}

///* ********************************************************************************************************************** *///
fn getZigVersion(allocator: std.mem.Allocator) []const u8 {
    var child = std.process.Child.init(&[_][]const u8{ "zig", "version" }, allocator);
    child.stdout_behavior = .Pipe;
    child.stderr_behavior = .Ignore;

    child.spawn() catch {
        return "0.16.0"; // Fallback version
    };

    // Read from pipe into buffer
    var buffer: [1024]u8 = undefined;
    const bytes_read = child.stdout.?.read(&buffer) catch {
        _ = child.wait() catch {};
        return "0.16.0";
    };

    _ = child.wait() catch {};

    // Allocate and copy the version string
    const version = allocator.dupe(u8, std.mem.trim(u8, buffer[0..bytes_read], &std.ascii.whitespace)) catch {
        return "0.16.0";
    };

    return version;
}

///* ********************************************************************************************************************** *///
fn updateBuildZonVersion(allocator: std.mem.Allocator) void {
    const zon_path = std.fmt.allocPrint(allocator, "{s}/build.zig.zon", .{config.rootdir}) catch {
        return;
    };
    defer allocator.free(zon_path);

    // Read the file
    const file = std.fs.cwd().openFile(zon_path, .{}) catch {
        return;
    };
    defer file.close();

    const file_size = file.getEndPos() catch return;
    const content = allocator.alloc(u8, file_size) catch return;
    defer allocator.free(content);

    _ = file.readAll(content) catch return;

    // Get actual Zig version
    const zig_version = getZigVersion(allocator);

    // Replace the version line
    const new_content = std.mem.replaceOwned(u8, allocator, content, "0.16.0-dev.932+6568f0f75", zig_version) catch {
        return;
    };
    defer allocator.free(new_content);

    // Write back
    const out_file = std.fs.cwd().createFile(zon_path, .{}) catch {
        return;
    };
    defer out_file.close();

    out_file.writeAll(new_content) catch {};
}

///* ********************************************************************************************************************** *///
fn runZigInit() void {
    std.debug.print("Running 'zig init' in {s}...\n", .{config.rootdir});

    var child = std.process.Child.init(&[_][]const u8{ "zig", "init" }, std.heap.page_allocator);
    child.cwd = config.rootdir;
    child.stdout_behavior = .Inherit;
    child.stderr_behavior = .Inherit;

    const result = child.spawnAndWait() catch |err| {
        std.debug.print("Error: Failed to run 'zig init': {}\n", .{err});
        std.process.exit(1);
    };

    switch (result) {
        .Exited => |code| {
            if (code != 0) {
                std.debug.print("Error: 'zig init' failed with exit code {}\n", .{code});
                std.process.exit(1);
            }
        },
        else => {
            std.debug.print("Error: 'zig init' terminated abnormally\n", .{});
            std.process.exit(1);
        },
    }

    std.debug.print("✓ Project initialized\n", .{});
}

///* ********************************************************************************************************************** *///
fn installDependencies(template: Template) void {
    if (template.deps.len == 0) {
        return;
    }

    std.debug.print("\nInstalling dependencies...\n", .{});

    for (template.deps) |dep| {
        std.debug.print("  Fetching {s} from {s}...\n", .{ dep.name, dep.url });

        var child = std.process.Child.init(&[_][]const u8{ "zig", "fetch", "--save", dep.url }, std.heap.page_allocator);
        child.cwd = config.rootdir;
        child.stdout_behavior = .Inherit;
        child.stderr_behavior = .Inherit;

        const result = child.spawnAndWait() catch |err| {
            std.debug.print("Error: Failed to fetch {s}: {}\n", .{ dep.name, err });
            std.process.exit(1);
        };

        switch (result) {
            .Exited => |code| {
                if (code != 0) {
                    std.debug.print("Error: 'zig fetch' failed for {s} with exit code {}\n", .{ dep.name, code });
                    std.process.exit(1);
                }
            },
            else => {
                std.debug.print("Error: 'zig fetch' for {s} terminated abnormally\n", .{dep.name});
                std.process.exit(1);
            },
        }

        std.debug.print("  ✓ {s} installed\n", .{dep.name});
    }

    std.debug.print("✓ All dependencies installed\n", .{});
}

///* ********************************************************************************************************************** *///
fn copyTemplateFiles(allocator: std.mem.Allocator, template: Template) void {
    if (template.copy.len == 0) {
        return;
    }

    std.debug.print("\nCopying template files...\n", .{});

    // Get executable directory for template file paths
    const exe_dir = getExeDir(allocator) catch |err| {
        std.debug.print("Error: Could not get executable directory: {}\n", .{err});
        std.process.exit(1);
    };
    defer allocator.free(exe_dir);

    // Open the target directory
    var target_dir = std.fs.cwd().openDir(config.rootdir, .{}) catch |err| {
        std.debug.print("Error: Cannot open target directory '{s}': {}\n", .{ config.rootdir, err });
        std.process.exit(1);
    };
    defer target_dir.close();

    for (template.copy) |file| {
        std.debug.print("  Copying {s} -> {s}\n", .{ file.src, file.dest });

        // Construct full path to source file relative to executable directory
        const src_path = std.fs.path.join(allocator, &[_][]const u8{ exe_dir, file.src }) catch |err| {
            std.debug.print("Warning: Could not construct path for {s}: {}\n", .{ file.src, err });
            continue;
        };
        defer allocator.free(src_path);

        // Read source file
        const src_file = std.fs.cwd().openFile(src_path, .{}) catch |err| {
            std.debug.print("Warning: Could not read template file {s}: {}\n", .{ src_path, err });
            continue;
        };
        defer src_file.close();

        const file_size = src_file.getEndPos() catch |err| {
            std.debug.print("Warning: Could not get size of {s}: {}\n", .{ file.src, err });
            continue;
        };

        const content = allocator.alloc(u8, file_size) catch |err| {
            std.debug.print("Warning: Could not allocate memory for {s}: {}\n", .{ file.src, err });
            continue;
        };
        defer allocator.free(content);

        _ = src_file.readAll(content) catch |err| {
            std.debug.print("Warning: Could not read {s}: {}\n", .{ file.src, err });
            continue;
        };

        // Perform variable substitution {{APP_NAME}} -> config.appname
        const substituted_content = std.mem.replaceOwned(u8, allocator, content, "{{APP_NAME}}", config.appname) catch |err| {
            std.debug.print("Warning: Could not substitute variables in {s}: {}\n", .{ file.src, err });
            continue;
        };
        defer allocator.free(substituted_content);

        // Write to destination (in the target directory)
        const dest_file = target_dir.createFile(file.dest, .{}) catch |err| {
            std.debug.print("Warning: Could not create {s}: {}\n", .{ file.dest, err });
            continue;
        };
        defer dest_file.close();

        dest_file.writeAll(substituted_content) catch |err| {
            std.debug.print("Warning: Could not write to {s}: {}\n", .{ file.dest, err });
            continue;
        };

        std.debug.print("  ✓ {s}\n", .{file.dest});
    }

    std.debug.print("✓ Template files copied\n", .{});
}

///* ********************************************************************************************************************** *///
fn findCommandPath(allocator: std.mem.Allocator, command: []const u8) ?[]const u8 {
    var child = std.process.Child.init(&[_][]const u8{ "which", command }, allocator);
    child.stdout_behavior = .Pipe;
    child.stderr_behavior = .Ignore;

    child.spawn() catch {
        return null;
    };

    var buffer: [1024]u8 = undefined;
    const bytes_read = child.stdout.?.read(&buffer) catch {
        _ = child.wait() catch {};
        return null;
    };

    const result = child.wait() catch {
        return null;
    };

    if (result != .Exited or result.Exited != 0) {
        return null;
    }

    const path = std.mem.trim(u8, buffer[0..bytes_read], &std.ascii.whitespace);
    return allocator.dupe(u8, path) catch null;
}

///* ********************************************************************************************************************** *///
fn generateVSCodeConfig(allocator: std.mem.Allocator) void {
    if (config.no_vscode) {
        return;
    }

    std.debug.print("\nGenerating VS Code configuration...\n", .{});

    // Find zig and zls paths
    const zig_path = findCommandPath(allocator, "zig") orelse "zig";
    defer if (!std.mem.eql(u8, zig_path, "zig")) allocator.free(zig_path);

    const zls_path = findCommandPath(allocator, "zls");
    defer if (zls_path) |path| allocator.free(path);

    // Create .vscode directory
    const vscode_path = std.fmt.allocPrint(allocator, "{s}/.vscode", .{config.rootdir}) catch {
        std.debug.print("Warning: Could not generate VS Code config path\n", .{});
        return;
    };
    defer allocator.free(vscode_path);

    std.fs.cwd().makePath(vscode_path) catch |err| {
        std.debug.print("Warning: Could not create .vscode directory: {}\n", .{err});
        return;
    };

    // Create tasks.json
    const tasks_json =
        \\{
        \\  "version": "2.0.0",
        \\  "tasks": [
        \\    {
        \\      "label": "build",
        \\      "type": "shell",
        \\      "command": "zig build",
        \\      "problemMatcher": ["$gcc"],
        \\      "group": {
        \\        "kind": "build",
        \\        "isDefault": true
        \\      }
        \\    },
        \\    {
        \\      "label": "run",
        \\      "type": "shell",
        \\      "command": "zig build run",
        \\      "problemMatcher": []
        \\    },
        \\    {
        \\      "label": "test",
        \\      "type": "shell",
        \\      "command": "zig build test",
        \\      "problemMatcher": ["$gcc"]
        \\    }
        \\  ]
        \\}
    ;

    const tasks_path = std.fmt.allocPrint(allocator, "{s}/tasks.json", .{vscode_path}) catch {
        std.debug.print("Warning: Could not generate tasks.json path\n", .{});
        return;
    };
    defer allocator.free(tasks_path);

    const tasks_file = std.fs.cwd().createFile(tasks_path, .{}) catch |err| {
        std.debug.print("Warning: Could not create tasks.json: {}\n", .{err});
        return;
    };
    defer tasks_file.close();

    tasks_file.writeAll(tasks_json) catch |err| {
        std.debug.print("Warning: Could not write tasks.json: {}\n", .{err});
        return;
    };

    // Create settings.json with detected paths
    if (zls_path == null) {
        std.debug.print("Warning: zls not found in PATH. Install it for better IDE support:\n", .{});
        std.debug.print("  https://github.com/zigtools/zls\n", .{});
    }

    const settings_json_fmt =
        \\{{
        \\  "zig.path": "{s}",
        \\  "zig.zls.path": "{s}",
        \\  "editor.formatOnSave": true,
        \\  "files.associations": {{
        \\    "*.zig": "zig"
        \\  }}
        \\}}
    ;

    const settings_json = std.fmt.allocPrint(allocator, settings_json_fmt, .{ zig_path, zls_path orelse "zls" }) catch {
        std.debug.print("Warning: Could not format settings.json\n", .{});
        return;
    };
    defer allocator.free(settings_json);

    const settings_path = std.fmt.allocPrint(allocator, "{s}/settings.json", .{vscode_path}) catch {
        std.debug.print("Warning: Could not generate settings.json path\n", .{});
        return;
    };
    defer allocator.free(settings_path);

    const settings_file = std.fs.cwd().createFile(settings_path, .{}) catch |err| {
        std.debug.print("Warning: Could not create settings.json: {}\n", .{err});
        return;
    };
    defer settings_file.close();

    settings_file.writeAll(settings_json) catch |err| {
        std.debug.print("Warning: Could not write settings.json: {}\n", .{err});
        return;
    };

    // Create launch.json
    const launch_json_fmt =
        \\{{
        \\  "version": "0.2.0",
        \\  "configurations": [
        \\    {{
        \\      "name": "Debug",
        \\      "type": "lldb",
        \\      "request": "launch",
        \\      "program": "${{workspaceFolder}}/zig-out/bin/{s}",
        \\      "args": [],
        \\      "cwd": "${{workspaceFolder}}",
        \\      "preLaunchTask": "build"
        \\    }}
        \\  ]
        \\}}
    ;

    const launch_json = std.fmt.allocPrint(allocator, launch_json_fmt, .{config.appname}) catch {
        std.debug.print("Warning: Could not format launch.json\n", .{});
        return;
    };
    defer allocator.free(launch_json);

    const launch_path = std.fmt.allocPrint(allocator, "{s}/launch.json", .{vscode_path}) catch {
        std.debug.print("Warning: Could not generate launch.json path\n", .{});
        return;
    };
    defer allocator.free(launch_path);

    const launch_file = std.fs.cwd().createFile(launch_path, .{}) catch |err| {
        std.debug.print("Warning: Could not create launch.json: {}\n", .{err});
        return;
    };
    defer launch_file.close();

    launch_file.writeAll(launch_json) catch |err| {
        std.debug.print("Warning: Could not write launch.json: {}\n", .{err});
        return;
    };

    // Check if lldb is available
    const lldb_path = findCommandPath(allocator, "lldb");
    if (lldb_path) |path| {
        allocator.free(path);
    } else {
        std.debug.print("Warning: lldb not found in PATH. Install it for debugging support:\n", .{});
        std.debug.print("  Ubuntu/Debian: sudo apt install lldb\n", .{});
        std.debug.print("  Fedora: sudo dnf install lldb\n", .{});
        std.debug.print("  macOS: Install Xcode Command Line Tools\n", .{});
    }

    std.debug.print("✓ VS Code configuration generated\n", .{});
}

///* ********************************************************************************************************************** *///
fn generateInit() !void {
    checkApplicationName();
    checkAndCreateDirectory();

    // Load the template
    const allocator = std.heap.page_allocator;

    // If no template was specified, prompt the user to select one
    const template_name = if (config.template.len == 0)
        try selectTemplateInteractively(allocator)
    else
        config.template;

    const template = try loadTemplate(allocator, template_name);

    std.debug.print("Using template: {s}\n", .{template_name});
    std.debug.print("{s}\n\n", .{template.description});

    // Run zig init
    runZigInit();

    // Update build.zig.zon with correct Zig version
    updateBuildZonVersion(allocator);

    // Install dependencies
    installDependencies(template);

    // Copy template files
    copyTemplateFiles(allocator, template);

    // Generate VS Code files
    generateVSCodeConfig(allocator);

    std.debug.print("\n✓ Project '{s}' created successfully in {s}\n", .{ config.appname, config.rootdir });
}
