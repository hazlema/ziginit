const std = @import("std");
const cli = @import("cli");

var config = struct {
    verbose: bool = false,
    name: []const u8 = "World",
}{};

pub fn main() !void {
    var r = try cli.AppRunner.init(std.heap.page_allocator);

    const app = cli.App{
        .command = cli.Command{
            .name = "mycli",
            .description = .{
                .one_line = "A simple CLI application",
            },
            .options = try r.allocOptions(&.{
                .{
                    .long_name = "verbose",
                    .short_alias = 'v',
                    .help = "Enable verbose output",
                    .value_ref = r.mkRef(&config.verbose),
                },
                .{
                    .long_name = "name",
                    .short_alias = 'n',
                    .help = "Name to greet",
                    .value_ref = r.mkRef(&config.name),
                },
            }),
            .target = cli.CommandTarget{
                .action = cli.CommandAction{ .exec = run },
            },
        },
    };

    return r.run(&app);
}

fn run() !void {
    if (config.verbose) {
        std.debug.print("Verbose mode enabled\n", .{});
    }
    std.debug.print("Hello, {s}!\n", .{config.name});
}
