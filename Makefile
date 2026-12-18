APP_NAME := AgenticBAR
export MACOSX_DEPLOYMENT_TARGET := 13.0
RELEASE_DIR := .build/release
APP_DIR := $(RELEASE_DIR)/$(APP_NAME).app
INSTALL_DIR ?= $(HOME)/Applications
INSTALL_APP := $(INSTALL_DIR)/$(APP_NAME).app
VERSION := $(shell sed -n '/<key>CFBundleShortVersionString<\/key>/{n;s/.*<string>\([^<]*\)<\/string>.*/\1/p;}' packaging/Info.plist)
DIST_ROOT := dist
DIST_NAME := $(APP_NAME)-$(VERSION)-macOS
DIST_DIR := $(DIST_ROOT)/$(DIST_NAME)
DIST_ZIP := $(DIST_ROOT)/$(DIST_NAME).zip
.PHONY: build package test install uninstall clean dist

build: package

package:
	swift build -c release --triple arm64-apple-macosx13.0
	swift build -c release --triple x86_64-apple-macosx13.0
	mkdir -p "$(RELEASE_DIR)"
	@set -eu; \
	arm_bin="$$(find .build -type f -path '*/arm64*/release/$(APP_NAME)' ! -path '*.dSYM/*' ! -path '*.app/*' | head -n 1)"; \
	intel_bin="$$(find .build -type f -path '*/x86_64*/release/$(APP_NAME)' ! -path '*.dSYM/*' ! -path '*.app/*' | head -n 1)"; \
	echo "lipo $$arm_bin + $$intel_bin"; \
	test -n "$$arm_bin"; \
	test -n "$$intel_bin"; \
	lipo -create "$$arm_bin" "$$intel_bin" -output "$(RELEASE_DIR)/$(APP_NAME)"; \
	file "$(RELEASE_DIR)/$(APP_NAME)" | grep -q executable
	mkdir -p "$(APP_DIR)/Contents/MacOS"
	cp "$(RELEASE_DIR)/$(APP_NAME)" "$(APP_DIR)/Contents/MacOS/$(APP_NAME)"
	cp packaging/Info.plist "$(APP_DIR)/Contents/Info.plist"
	mkdir -p "$(APP_DIR)/Contents/Resources"
	cp Resources/MenuBarIcon.png "$(APP_DIR)/Contents/Resources/MenuBarIcon.png"
	cp Resources/MenuBarIcon@2x.png "$(APP_DIR)/Contents/Resources/MenuBarIcon@2x.png"
	@mkdir -p "$(RELEASE_DIR)/asset-output"
	@if actool --compile "$(RELEASE_DIR)/asset-output" --platform macosx --minimum-deployment-target 13.0 --app-icon AppIcon "Resources/AppIcon.xcassets" >/dev/null 2>&1; then \
		if [ -f "$(RELEASE_DIR)/asset-output/Assets.car" ]; then cp "$(RELEASE_DIR)/asset-output/Assets.car" "$(APP_DIR)/Contents/Resources/Assets.car"; fi; \
		for icon in "$(RELEASE_DIR)/asset-output"/AppIcon*.icns; do [ -f "$$icon" ] && cp "$$icon" "$(APP_DIR)/Contents/Resources/" || true; done; \
	else \
		mkdir -p "$(RELEASE_DIR)/asset-output/AppIcon.iconset"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_16_16_1x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_16x16.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_16_16_2x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_16x16@2x.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_32_32_1x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_32x32.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_32_32_2x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_32x32@2x.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_128_128_1x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_128x128.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_128_128_2x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_128x128@2x.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_256_256_1x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_256x256.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_256_256_2x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_256x256@2x.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_512_512_1x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_512x512.png"; \
		cp Resources/AppIcon.xcassets/AppIcon.appiconset/icon_512_512_2x.png "$(RELEASE_DIR)/asset-output/AppIcon.iconset/icon_512x512@2x.png"; \
		iconutil -c icns "$(RELEASE_DIR)/asset-output/AppIcon.iconset" -o "$(RELEASE_DIR)/asset-output/AppIcon.icns" >/dev/null 2>&1 || true; \
		if [ -f "$(RELEASE_DIR)/asset-output/AppIcon.icns" ]; then cp "$(RELEASE_DIR)/asset-output/AppIcon.icns" "$(APP_DIR)/Contents/Resources/AppIcon.icns"; fi; \
	fi
	@if command -v codesign >/dev/null 2>&1; then \
		codesign --force --sign - "$(APP_DIR)" >/dev/null 2>&1 || true; \
	fi
	@echo "Built $(APP_DIR)"
	@lipo -info "$(APP_DIR)/Contents/MacOS/$(APP_NAME)"

# Unsigned zip for other Macs. The copy in .build may carry a same-machine
# ad-hoc signature; that signature is removed here so Gatekeeper does not
# report a downloaded copy as damaged.
dist: package
	rm -rf "$(DIST_DIR)" "$(DIST_ZIP)"
	mkdir -p "$(DIST_DIR)"
	ditto "$(APP_DIR)" "$(DIST_DIR)/$(APP_NAME).app"
	@if command -v codesign >/dev/null 2>&1; then codesign --remove-signature "$(DIST_DIR)/$(APP_NAME).app" >/dev/null 2>&1 || true; fi
	cp packaging/Install.txt "$(DIST_DIR)/Install.txt"
	ditto -c -k --keepParent "$(DIST_DIR)" "$(DIST_ZIP)"
	rm -rf "$(DIST_DIR)"
	@echo "Built $(DIST_ZIP)"
	@if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$(DIST_ZIP)"; fi

test:
	swift test

install: build
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_APP)"
	ditto "$(APP_DIR)" "$(INSTALL_APP)"
	@echo "Installed $(INSTALL_APP)"

uninstall:
	-pkill -x "$(APP_NAME)" 2>/dev/null || true
	rm -rf "$(INSTALL_APP)"
	@echo "Removed $(INSTALL_APP); user config in ~/.agenticbar is left untouched"

clean:
	rm -rf .build dist
