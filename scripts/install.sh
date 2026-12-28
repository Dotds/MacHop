#!/bin/bash
# Test, build, back up an existing MacHop, then replace it and launch the Chinese edition.
set -euo pipefail
cd "$(dirname "$0")/.."
target=/Applications/MacHop.app
domain=local.machop
scripts/test.sh
scripts/build.sh
if [[ -L "$target" ]] || { [[ -e "$target" ]] && [[ "$(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist")" != "$domain" ]]; }; then
    echo "目标路径已被其他项目占用，已停止安装。" >&2
    exit 1
fi

stage=$(mktemp -d /Applications/.machop-zh.XXXXXXXX)
cleanup_install() {
    if [[ -d "$stage/previous.app" && ! -e "$target" ]]; then
        mv "$stage/previous.app" "$target" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup_install EXIT
ditto build/MacHop.app "$stage/MacHop.app"
codesign --verify --strict --deep "$stage/MacHop.app"

if [[ -d "$target" ]]; then
    root="$HOME/Library/Application Support/MacHop/Backups"
    mkdir -p "$root"
    backup=$(mktemp -d "$root/$(date +%Y%m%d-%H%M%S)-XXXXXXXX")
    ditto -c -k --sequesterRsrc --keepParent "$target" "$backup/MacHop.app.zip"
    ditto -x -k "$backup/MacHop.app.zip" "$stage/verify"
    diff -qr "$target/Contents" "$stage/verify/MacHop.app/Contents"
    echo "已备份原应用到 $backup"

    # Ask only this installed copy to quit, so it can release held keys and save settings.
    swift -e '
        import AppKit
        let url = URL(fileURLWithPath: "/Applications/MacHop.app").standardizedFileURL
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: "local.machop") {
            guard app.bundleURL?.standardizedFileURL.path == url.path else { continue }
            if !app.terminate() { exit(1) }
        }
    '
    for _ in $(seq 1 30); do
        pgrep -f '^/Applications/MacHop[.]app/Contents/MacOS/MacHop( |$)' >/dev/null || break
        sleep 0.3
    done
    if pgrep -f '^/Applications/MacHop[.]app/Contents/MacOS/MacHop( |$)' >/dev/null; then
        echo "MacHop 仍在运行，已停止替换。" >&2
        exit 1
    fi
    if defaults read "$domain" >/dev/null 2>&1; then
        defaults export "$domain" "$backup/$domain.plist" >/dev/null
        plutil -lint "$backup/$domain.plist"
    fi
    mv "$target" "$stage/previous.app"
fi
mv "$stage/MacHop.app" "$target"
if ! codesign --verify --strict --deep "$target" || ! open "$target"; then
    mv "$target" "$stage/failed.app"
    exit 1
fi
echo "已安装 $target"
