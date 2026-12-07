#!/bin/bash
# Copies the one shared component into every app. Run after changing anything under shared/.
set -e
cd "$(dirname "$0")"
cp shared/updatecheck/AppUpdate.kt app/src/main/java/com/shared/updatecheck/AppUpdate.kt
echo "synced AppUpdate.kt"
