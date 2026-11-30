#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
checks_dir="${MARKTO_CHECKS_DIR:-scratch/check-macos}"
mkdir -p "$checks_dir/module-cache"
run_dir=$(mktemp -d "$checks_dir/run.XXXXXXXX")
printf 'Validation outputs: %s\n' "$run_dir"

swiftc -warnings-as-errors -module-cache-path "$checks_dir/module-cache" \
    MarkTo/Models/*.swift MarkTo/Services/AppSettings.swift MarkTo/ViewModels/*.swift \
    scripts/run_test_suite.swift -o "$run_dir/standalone"
"$run_dir/standalone"

xcodebuild test -quiet -project MarkTo.xcodeproj -scheme MarkTo -configuration Debug \
    -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$checks_dir/TestDerivedData" \
    -resultBundlePath "$run_dir/Unit.xcresult" -only-testing:MarkToTests -parallel-testing-enabled NO \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES

archive_version() {
    local scheme="$1" configuration="$2"
    local archive="$run_dir/$scheme.xcarchive"
    local app="$archive/Products/Applications/MarkTo.app"
    local plist="$app/Contents/Info.plist"
    local version build architectures

    xcodebuild archive -quiet -project MarkTo.xcodeproj -scheme "$scheme" -configuration "$configuration" \
        -destination 'generic/platform=macOS' -derivedDataPath "$checks_dir/ArchiveDerivedData" \
        -archivePath "$archive" ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
        CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES >&2 || return

    version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")
    build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")
    architectures=$(xcrun lipo -archs "$app/Contents/MacOS/MarkTo")
    if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ || ! "$build" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
        printf 'Invalid bundle metadata in %s\n' "$archive" >&2
        return 1
    fi
    if [[ " $architectures " != *" arm64 "* || " $architectures " != *" x86_64 "* ]]; then
        printf 'Expected a universal archive for %s, got %s\n' "$scheme" "$architectures" >&2
        return 1
    fi
    printf '%s %s (%s), %s\n' "$scheme" "$version" "$build" "$architectures" >&2
    printf '%s (%s)\n' "$version" "$build"
}

developer_id_version=$(archive_version MarkTo Release)
app_store_version=$(archive_version MarkTo-AppStore AppStore)
if [[ "$developer_id_version" != "$app_store_version" ]]; then
    printf 'Archive versions differ: %s and %s\n' "$developer_id_version" "$app_store_version" >&2
    exit 1
fi
