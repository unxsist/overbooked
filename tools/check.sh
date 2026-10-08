#!/bin/bash
# Headless parse check of all scripts; prints errors with locations.
cd "$(dirname "$0")/.."
timeout 120 godot --headless --import 2>&1 | grep -A1 -E "SCRIPT ERROR|^ERROR" | grep -v "Failed to compile depended" | grep -v "^--$" | head -${1:-20}
