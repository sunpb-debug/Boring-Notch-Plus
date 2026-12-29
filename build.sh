#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
sed '/^import SwiftUI/,$d' boringNotch/IslandPlus.swift > .build/Test.swift
cat LogicTests.swift >> .build/Test.swift
swift .build/Test.swift
python3 scripts/dependencies.py
xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Release -destination 'platform=macOS,arch=arm64' -derivedDataPath "$PWD/.build" CODE_SIGN_IDENTITY=- ENABLE_HARDENED_RUNTIME=NO ONLY_ACTIVE_ARCH=YES DEBUG_INFORMATION_FORMAT=dwarf COMPILER_INDEX_STORE_ENABLE=NO ENABLE_DEBUG_DYLIB=NO build
codesign --verify --deep --strict ".build/Build/Products/Release/Boring Notch Plus.app"
