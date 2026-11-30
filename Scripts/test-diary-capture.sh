#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
BUILD=$(mktemp -d /tmp/octoshot-diary-capture.XXXXXX)
trap 'rm -rf "$BUILD"' EXIT
FLAGS=(-sdk "$SDK" -target arm64-apple-macosx14.0 -swift-version 5 -module-cache-path "$BUILD/cache")
swiftc "${FLAGS[@]}" -parse-as-library -emit-library -emit-module -module-name OctoshotCore \
    OctoshotCore/YijiangDiary/Diary{ActivitySource,CaptureCoordinator,Settings,ExclusionPolicy,WindowAggregator,Recorder,Store,Janitor,KeyProvider,AgentService,DailyReport,InsightAnalyzer,MarkdownExporter}.swift \
    OctoshotCore/SensitivePatternMatcher.swift OctoshotCore/RedactionModels.swift \
    -emit-module-path "$BUILD/OctoshotCore.swiftmodule" -o "$BUILD/libOctoshotCore.dylib"
swiftc "${FLAGS[@]}" -parse-as-library -I "$BUILD" -L "$BUILD" -lOctoshotCore \
    -Xlinker -rpath -Xlinker "$BUILD" OctoshotCoreTests/DiaryCaptureScenarios.swift \
    Tools/diary-capture-assertions/main.swift -o "$BUILD/diary-capture-assertions"
"$BUILD/diary-capture-assertions"
