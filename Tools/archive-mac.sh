#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

# Swift package macros run on macOS while the app runs on Catalyst. Both use
# macosx for archive staging, so include the effective platform in the path.
exec xcodebuild \
    -project "$repo_root/AIPrompts.xcodeproj" \
    -scheme AIPrompts \
    -configuration Release \
    -destination 'generic/platform=macOS,variant=Mac Catalyst' \
    'UNINSTALLED_PRODUCTS_DIR=$(TEMP_ROOT)/UninstalledProducts$(EFFECTIVE_PLATFORM_NAME)' \
    "$@" archive
