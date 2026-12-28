#!/bin/zsh
set -e
cd "${0:A:h}"
device=$(xcrun simctl list devices available -j | python3 -c 'import sys,json
devices=[d for k,v in json.load(sys.stdin)["devices"].items() if "iOS-" in k and int(k.split("iOS-")[1].split("-")[0])>=18 for d in v if "iPhone" in d["name"]]
if not devices: sys.exit("需要安装 iOS 18 或以上的 iPhone 模拟器")
print(max(devices,key=lambda d:(d["state"]=="Booted",d["name"]=="iPhone 17 Pro"))["udid"])')
xcodebuild -quiet -project WalkQuest.xcodeproj -scheme WalkQuest -destination id="$device" -derivedDataPath .build CODE_SIGNING_ALLOWED=NO build
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" .build/Build/Products/Debug-iphonesimulator/WalkQuest.app
open -a Simulator --args -CurrentDeviceUDID "$device"
xcrun swiftc Shared/IslandLife.swift Shared/StoryCatalog.swift Shared/SessionStore.swift Tests/MotionDemo.swift -o .build/MakeMotionDemo
demo="$(.build/MakeMotionDemo --ending)"
SIMCTL_CHILD_WALKQUEST_DEMO="$demo" xcrun simctl launch --terminate-running-process "$device" com.walkquest.app --ui-testing --station-smoke
