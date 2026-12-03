#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/QuickNewFile.app"
EXT_BUNDLE="$APP_BUNDLE/Contents/PlugIns/QuickNewFileExt.appex"
INSTALL_PATH="/Applications/QuickNewFile.app"

INSTALL=0
LAUNCH=0
for arg in "$@"; do
    case "$arg" in
        --install) INSTALL=1 ;;
        --launch)  LAUNCH=1 ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" \
         "$APP_BUNDLE/Contents/Resources" \
         "$EXT_BUNDLE/Contents/MacOS"

echo "[1/5] Generating AppIcon.icns and built-in document templates..."
ICON_TOOL="$BUILD_DIR/gen_icon"
ICONSET="$BUILD_DIR/AppIcon.iconset"
mkdir -p "$BUILD_DIR"
swiftc -O "$ROOT_DIR/scripts/gen_icon.swift" -o "$ICON_TOOL"
"$ICON_TOOL" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$ICON_TOOL" "$ICONSET"
python3 "$ROOT_DIR/scripts/gen_templates.py" "$APP_BUNDLE/Contents/Resources/Templates"

echo "[2/5] Compiling Finder Sync extension (QuickNewFileExt.appex)..."
clang -Os -Wall -Wextra -Werror=implicit-function-declaration -fobjc-arc \
    -fapplication-extension -e _NSExtensionMain \
    -mmacosx-version-min=12.0 \
    -framework Cocoa -framework FinderSync \
    "$ROOT_DIR/Shared/QNFConfig.m" \
    "$ROOT_DIR/Extension/FinderSync.m" \
    -o "$EXT_BUNDLE/Contents/MacOS/QuickNewFileExt"

echo "[3/5] Compiling Menu Bar host app (QuickNewFile.app)..."
clang -Os -Wall -Wextra -Werror=implicit-function-declaration -fobjc-arc \
    -mmacosx-version-min=12.0 \
    -framework Cocoa -framework FinderSync \
    "$ROOT_DIR/Shared/QNFConfig.m" \
    "$ROOT_DIR/Shared/QNFFileCreator.m" \
    "$ROOT_DIR/Host/QNFExtensionManager.m" \
    "$ROOT_DIR/Host/QNFPromptPanel.m" \
    "$ROOT_DIR/Host/QNFSettingsWindow.m" \
    "$ROOT_DIR/Host/QNFAppDelegate.m" \
    "$ROOT_DIR/Host/main.m" \
    -o "$APP_BUNDLE/Contents/MacOS/QuickNewFile"

echo "[4/5] Copying plists and code signing..."
cp "$ROOT_DIR/Resources/Host-Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/Ext-Info.plist" "$EXT_BUNDLE/Contents/Info.plist"

codesign --force --sign - --entitlements "$ROOT_DIR/Resources/Ext.entitlements" "$EXT_BUNDLE"
codesign --force --sign - "$APP_BUNDLE"

echo "[5/5] Build succeeded: $APP_BUNDLE"

if [[ "$INSTALL" -eq 1 ]]; then
    echo "Installing to $INSTALL_PATH..."
    killall QuickNewFile QuickNewFileExt 2>/dev/null || true
    pluginkit -e ignore -i local.quicknewfile.app.ext 2>/dev/null || true
    rm -rf "$INSTALL_PATH"
    cp -R "$APP_BUNDLE" "$INSTALL_PATH"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R -trusted "$INSTALL_PATH"
    pluginkit -e use -i local.quicknewfile.app.ext
    echo "Installed and enabled Finder Sync extension."
fi

if [[ "$LAUNCH" -eq 1 ]]; then
    TARGET_APP="$APP_BUNDLE"
    if [[ "$INSTALL" -eq 1 ]]; then
        TARGET_APP="$INSTALL_PATH"
    fi
    echo "Launching $TARGET_APP..."
    open "$TARGET_APP"
fi
