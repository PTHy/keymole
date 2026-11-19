#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

if xcode-select -p | grep -q CommandLineTools; then
    FRAMEWORKS=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
    exec swift test --disable-xctest \
        -Xswiftc -F -Xswiftc "$FRAMEWORKS" \
        -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
        -Xlinker -F -Xlinker "$FRAMEWORKS" \
        -Xlinker -rpath -Xlinker "$FRAMEWORKS"
fi
exec swift test
