#!/bin/zsh
# Builds Hush.app, installs it to /Applications and relaunches it.
set -e
cd "$(dirname "$0")"
swift build -c release
APP=Hush.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
cp .build/release/Hush $APP/Contents/MacOS/
mkdir -p $APP/Contents/Resources/Fonts && cp Fonts/*.ttf Fonts/OFL-*.txt Fonts/LICENSE-*.txt $APP/Contents/Resources/Fonts/
[ -f AppIcon.icns ] && cp AppIcon.icns $APP/Contents/Resources/
cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Hush</string>
  <key>CFBundleIdentifier</key><string>local.hush</string>
  <key>CFBundleExecutable</key><string>Hush</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Hush talks to your earbuds over Bluetooth to change their settings.</string>
</dict></plist>
PLIST
codesign --force --sign - $APP

pkill -x Hush && sleep 1 || true
rm -rf /Applications/$APP
mv $APP /Applications/
open /Applications/$APP
echo "Installed and launched /Applications/$APP"
