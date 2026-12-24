#!/bin/bash
# Builds Telrei for the iPhone simulator and for a real iPhone (not signed), and takes pictures of every page
set -eo pipefail
NOTES="Test build of Telrei for iPhone 1.0.0 (commit $GITHUB_SHA). It runs in the iPhone simulator on a Mac. It is not signed: it can't be installed on an iPhone until there is an Apple Developer account. Source code is in this repository under the GPLv3 license."
publish() { # everything that is ready so far
  gh release delete test-build --cleanup-tag --yes || true; sleep 5
  gh release create test-build "$@" --target "$GITHUB_SHA" --prerelease --title "Telrei for iPhone test build" --notes "$NOTES"
}
X=$(ls -d /Applications/Xcode_*.app | grep -v -i beta | sort -V | tail -1); sudo xcode-select -s "$X"; xcodebuild -version; uname -m
for i in 1 2 3; do xcodebuild -resolvePackageDependencies -project LinphoneApp.xcodeproj -scheme Linphone -derivedDataPath DD > pkg.log 2>&1 && break; sleep 20; done
echo "== Do the parts have the Apple chip simulator?"
find DD/SourcePackages/artifacts -type d -name '*simulator*' -path '*.xcframework/*' -maxdepth 7 | sed 's#.*/\([^/]*\.xcframework\)/#\1 #' | sort | uniq | head -60
A="arm64 x86_64"
if find DD/SourcePackages/artifacts -type d -name '*simulator*' -path '*.xcframework/*' | grep -qv 'arm64'; then echo "some parts are Intel only"; A=x86_64; fi
defaults write com.apple.dt.Xcode IDEBuildingContinueBuildingAfterErrors -bool YES
echo "== Building for: $A"
if ! xcodebuild build -project LinphoneApp.xcodeproj -scheme Linphone -configuration Debug -destination 'generic/platform=iOS Simulator' \
   -derivedDataPath DD -skipMacroValidation -skipPackagePluginValidation ARCHS="$A" ONLY_ACTIVE_ARCH=NO \
   CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=YES > sim.log 2>&1; then
  echo "== ERRORS"; grep -hE 'error:' sim.log | sort -u | sed "s#$PWD/##" | head -120; tail -5 sim.log; exit 1
fi
SIM=$(find DD/Build/Products/Debug-iphonesimulator -maxdepth 1 -name '*.app' | head -1); du -sh "$SIM"
lipo -archs "$SIM"/$(plutil -extract CFBundleExecutable raw "$SIM/Info.plist")* 2>/dev/null || true
grep -nE 'media_encryption|linphone\.org' "$SIM/linphonerc-default" "$SIM/assistant_third_party_default_values" || true
rm -rf out && mkdir out && ditto "$SIM" out/Telrei.app && (cd out && ditto -c -k --keepParent Telrei.app "$GITHUB_WORKSPACE/Telrei-iPhone-simulator.zip")
set +e
echo "== Pictures"
mkdir -p shots
UDID=$(xcrun simctl list devices available -j | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];c=[x for k in sorted(d) if 'iOS' in k for x in d[k] if 'iPhone' in x['name'] and 'Pro' in x['name'] and 'Max' not in x['name']];print(c[-1]['udid'])")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b | tail -1
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$UDID" "$SIM"
B=$(plutil -extract CFBundleIdentifier raw "$SIM/Info.plist")
xcrun simctl privacy "$UDID" grant all "$B"
go() { xcrun simctl terminate "$UDID" "$B" 2>/dev/null; (xcrun simctl launch --console-pty "$UDID" "$B" "$@" > look.txt 2>&1 &); }
pic() { xcrun simctl io "$UDID" screenshot "shots/$1.png" >/dev/null 2>&1; }
go -telrei_shots YES; sleep 60; pic 01-permissions
go -welcome_view YES -telrei_shots YES -telrei_lookup telrei.telrei.com; sleep 45; pic 02-signin; grep -a TELREI_LOOKUP look.txt | tail -1
rm -f f; mkfifo f; (python3 scripts/demo/pretend_server.py < f > server.log 2>&1 &); exec 9> f
D="-welcome_view YES -telrei_demo YES"
go $D -telrei_tab 4; sleep 45
echo 'miss|203|David Kim' >&9; sleep 4; echo 'miss|206|Lily Nguyen' >&9; sleep 4
echo 'msg|202|Amy Brooks|Good morning! Your 9:30 visitors are here at the front desk.' >&9; sleep 1
echo 'msg|202|Amy Brooks|Can you come get them badges?' >&9; sleep 1
echo 'msg|204|Sofia Perez|Room 12 needs a phone check today' >&9; sleep 6
grep -a TELREI_DEMO look.txt
go $D -telrei_tab 4 -telrei_number 5550100187; sleep 36; pic 03-keypad
go $D -telrei_tab 4 -telrei_open call; sleep 38; pic 04-call; sleep 1
go $D -telrei_tab 1; sleep 34; pic 05-recents
go $D -telrei_tab 0; sleep 34; pic 06-contacts
go $D -telrei_tab 0 -telrei_open contact; sleep 37; pic 07-contact
go $D -telrei_tab 2; sleep 34; pic 08-messages
go $D -telrei_tab 2 -telrei_open chat; sleep 38; pic 09-chat
go $D -telrei_tab 5; sleep 34; pic 10-settings
xcrun simctl spawn "$UDID" launchctl list | grep "$B" && echo "The app is still running"
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i telrei
cat server.log | sort | uniq -c | sort -rn | head -20
publish Telrei-iPhone-simulator.zip shots/*.png
echo "== Real iPhone, not signed"
if xcodebuild build -project LinphoneApp.xcodeproj -scheme Linphone -configuration Release -destination 'generic/platform=iOS' -derivedDataPath DD \
   -skipMacroValidation -skipPackagePluginValidation CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO > dev.log 2>&1; then
  DEV=$(find DD/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' | head -1)
  mkdir -p ipa/Payload && ditto "$DEV" ipa/Payload/Telrei.app && (cd ipa && zip -qr ../Telrei-iPhone-unsigned.ipa Payload)
  gh release upload test-build Telrei-iPhone-unsigned.ipa
else
  grep -hE 'error:' dev.log | sort -u | head -40; exit 1
fi
