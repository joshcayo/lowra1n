#!/bin/bash
# l0wra1n build script — supports both signed & unsigned
# Unsigned: ./build.sh unsigned (for SideStore/AltStore/LiveContainer)
# Signed:   ./build.sh (requires ExportOptions.plist with Team ID)

set -e

PROJECT_NAME="l0wra1n"
SCHEME="l0wra1n"
CONFIGURATION="Release"
OUTPUT_DIR="./build"

MODE="${1:-signed}"  # "signed" or "unsigned"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${BLUE}[l0wra1n]${NC} $1"; }
success() { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; exit 1; }

clean() {
    log "Cleaning..."
    rm -rf "$OUTPUT_DIR"
    xcodebuild clean -scheme "$SCHEME" -configuration "$CONFIGURATION" -quiet
    success "Clean complete"
}

build_archive() {
    log "Building archive ($MODE)..."
    local sign_args=()
    if [ "$MODE" = "unsigned" ]; then
        sign_args=(CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO)
        warn "Building UNSIGNED IPA — SideStore/AltStore/LiveContainer will re-sign"
    else
        if grep -q "YOUR_TEAM_ID" ExportOptions.plist 2>/dev/null; then
            error "ExportOptions.plist has placeholder YOUR_TEAM_ID. Run './build.sh unsigned' or set Team ID."
        fi
        sign_args=(CODE_SIGN_STYLE=Manual)
    fi

    xcodebuild archive \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -archivePath "$OUTPUT_DIR/$PROJECT_NAME.xcarchive" \
        -destination "generic/platform=iOS" \
        "${sign_args[@]}" \
        | xcbeautify || exit ${PIPESTATUS[0]}

    success "Archive created"
}

export_ipa() {
    log "Exporting IPA ($MODE)..."

    if [ "$MODE" = "unsigned" ]; then
        # Generate unsigned ExportOptions.plist on the fly
        cat > "$OUTPUT_DIR/ExportOptions.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>compileBitcode</key><false/>
    <key>destination</key><string>export</string>
    <key>method</key><string>development</string>
    <key>signingStyle</key><string>manual</string>
    <key>stripSwiftSymbols</key><true/>
    <key>thinning</key><string>&lt;none&gt;</string>
</dict>
</plist>
EOF
        export_opts="$OUTPUT_DIR/ExportOptions.plist"
        sign_args=(CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="")
    else
        export_opts="ExportOptions.plist"
        sign_args=()
    fi

    xcodebuild -exportArchive \
        -archivePath "$OUTPUT_DIR/$PROJECT_NAME.xcarchive" \
        -exportPath "$OUTPUT_DIR" \
        -exportOptionsPlist "$export_opts" \
        "${sign_args[@]}" \
        | xcbeautify || exit ${PIPESTATUS[0]}

    IPA_PATH=$(find "$OUTPUT_DIR" -name "*.ipa" | head -1)
    [ -z "$IPA_PATH" ] && error "IPA not found in $OUTPUT_DIR"

    VERSION=$(date +"%Y%m%d-%H%M")
    NEW_NAME="$OUTPUT_DIR/${PROJECT_NAME}-${VERSION}-${MODE}.ipa"
    cp "$IPA_PATH" "$NEW_NAME"

    success "IPA exported: $NEW_NAME"
    echo ""
    echo "📦 Install via:"
    echo "   • SideStore: Open app → + → Select IPA"
    echo "   • AltStore:  AltServer → My Apps → +"
    echo "   • LiveContainer: Open app → Import IPA"
}

main() {
    echo "╔══════════════════════════════════════╗"
    echo "║       l0wra1n Build Script          ║"
    echo "║    Mode: $MODE"
    echo "╚══════════════════════════════════════╝"
    echo ""

    clean
    build_archive
    export_ipa

    echo ""
    success "Build complete! 🎉"
    echo ""
    echo "Next:"
    echo "1. Transfer IPA to iPhone (AirDrop, Files, etc.)"
    echo "2. Open in SideStore/AltStore/LiveContainer"
    echo "3. App installs with YOUR cert → trust in Settings → General → VPN & Device Management"
    echo "4. Open l0wra1n → allow sandbox escape → apply themes!"
}

main "$@"