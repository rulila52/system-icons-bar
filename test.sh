#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
SDK=$(xcrun --sdk macosx --show-sdk-path)
xcrun --sdk macosx swiftc -sdk "$SDK" -swift-version 5 -parse-as-library Favorites.swift FavoritePreferences.swift PanelGeometry.swift PanelGeometryTests.swift CompactStatusIcon.swift CompactStatusIconTests.swift FavoritesTests.swift -o "$STAGE/favorites-tests"
"$STAGE/favorites-tests"
