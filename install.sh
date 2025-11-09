#!/bin/bash

# Installation script for ziginit
# This script installs the ziginit tool to ~/.local/bin (or a custom location)

set -e

# Default installation directory
INSTALL_DIR="${HOME}/.local/bin"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --prefix)
            INSTALL_DIR="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [--prefix DIR]"
            echo ""
            echo "Options:"
            echo "  --prefix DIR    Install to DIR instead of ~/.local/bin"
            echo "  -h, --help      Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

echo "Building ziginit..."
zig build

echo "Installing to ${INSTALL_DIR}..."

# Create installation directory if it doesn't exist
mkdir -p "${INSTALL_DIR}"

# Copy the executable
cp zig-out/bin/ziginit "${INSTALL_DIR}/"

# Copy templates.json and templates directory
cp templates.json "${INSTALL_DIR}/"
cp -r templates "${INSTALL_DIR}/"

# Make executable
chmod +x "${INSTALL_DIR}/ziginit"

echo ""
echo "✓ Installation complete!"
echo ""
echo "ziginit has been installed to: ${INSTALL_DIR}/ziginit"
echo ""

# Check if install dir is in PATH
if [[ ":$PATH:" == *":${INSTALL_DIR}:"* ]]; then
    echo "You can now run: ziginit --dir myproject --name myapp"
else
    echo "NOTE: ${INSTALL_DIR} is not in your PATH."
    echo "Add it to your PATH by adding this line to your ~/.bashrc or ~/.zshrc:"
    echo ""
    echo "    export PATH=\"${INSTALL_DIR}:\$PATH\""
    echo ""
    echo "Then run: source ~/.bashrc (or ~/.zshrc)"
    echo ""
    echo "Or run directly: ${INSTALL_DIR}/ziginit --dir myproject --name myapp"
fi
