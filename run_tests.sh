#!/bin/sh
# Imports the project (registers class_name scripts) and runs the headless test suite.
cd "$(dirname "$0")" || exit 1
godot --headless --path . --import >/dev/null 2>&1
godot --headless --path . --script res://tests/run_tests.gd
