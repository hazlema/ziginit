const std = @import("std");
const rl = @import("raylib");

pub fn main() !void {
    // Init Raylib
    rl.initWindow(800, 600, "{{APP_NAME}}");
    rl.setTargetFPS(60);

    // Define clean up
    defer rl.closeWindow();

    // Gamee Loop
    while (!rl.windowShouldClose()) {
        rl.beginDrawing();
        defer rl.endDrawing();

        // Clear background with navy blue
        rl.clearBackground(rl.Color{ .r = 0, .g = 0, .b = 128, .a = 255 });

        // Center the text
        const text = "Lets start {{APP_NAME}}";
        const fontSize = 42;
        const textWidth = rl.measureText(text, fontSize);
        const screenWidth = 800;
        const screenHeight = 600;
        const x = @divTrunc(screenWidth - textWidth, 2);
        const y = @divTrunc(screenHeight - fontSize, 2);

        rl.drawText(text, x, y, fontSize, rl.Color.white);
    }
}
