# Pinned to the same tool versions as SolatKit. Override, e.g. `make lint SWIFTLINT=swiftlint`.
SWIFTFORMAT ?= mise x github:nicklockwood/SwiftFormat@0.63.0 -- swiftformat
SWIFTLINT ?= mise x aqua:realm/SwiftLint@0.65.1 -- swiftlint
SOURCES := Solat Packages/SolatCore/Package.swift Packages/SolatCore/Sources Packages/SolatCore/Tests
XCODEBUILD := xcodebuild -workspace Solat.xcworkspace -scheme Solat -destination 'platform=macOS' -derivedDataPath build/DerivedData

.PHONY: format lint check build test core-test clean

format:
	$(SWIFTFORMAT) $(SOURCES)

lint:
	$(SWIFTFORMAT) $(SOURCES) --lint
	$(SWIFTLINT) lint --strict

build:
	$(XCODEBUILD) build

test:
	$(XCODEBUILD) test

core-test:
	cd Packages/SolatCore && swift test

check: lint test

clean:
	rm -rf build Packages/SolatCore/.build

.PHONY: release-build release
TEAM_ID ?= 96ZJY6AYCD

release-build:
	$(XCODEBUILD) -configuration Release CODE_SIGN_STYLE=Manual CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO DEVELOPMENT_TEAM=$(TEAM_ID) \
		CODE_SIGN_IDENTITY="Developer ID Application" OTHER_CODE_SIGN_FLAGS=--timestamp build

release: release-build
	./Scripts/release.sh
