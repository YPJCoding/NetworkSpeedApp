.PHONY: build test run verify release dmg icon clean

APP := build/Network Speed.app

build:
	./App/build.sh

test:
	swift test

run: build
	open "$(APP)"

verify: build test
	codesign --verify --deep --strict --verbose=2 "$(APP)"
	plutil -lint "$(APP)/Contents/Info.plist"
	file "$(APP)/Contents/MacOS/NetworkSpeedApp" | grep -q 'universal binary'
	lipo "$(APP)/Contents/MacOS/NetworkSpeedApp" -verify_arch arm64
	lipo "$(APP)/Contents/MacOS/NetworkSpeedApp" -verify_arch x86_64

release: verify
	SKIP_BUILD=1 PACKAGE_FORMAT=all ./scripts/package-release.sh

dmg: verify
	SKIP_BUILD=1 PACKAGE_FORMAT=dmg ./scripts/package-release.sh

icon:
	./scripts/make-icon.sh

clean:
	rm -rf .build build dist
