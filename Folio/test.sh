#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
echo '[█░░░░░░░░░] Compiling tests'
swiftc -swift-version 5 -parse-as-library Sources/Library.swift Sources/FileActivity.swift Sources/Store.swift Tests/FolioTests.swift -o build/FolioTests
build/FolioTests
