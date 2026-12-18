APP_NAME := AgenticBAR
RELEASE_DIR := .build/release
APP_DIR := $(RELEASE_DIR)/$(APP_NAME).app
INSTALL_DIR ?= $(HOME)/Applications
INSTALL_APP := $(INSTALL_DIR)/$(APP_NAME).app

.PHONY: build package test install uninstall clean

build: package

package:
	swift build -c release
	mkdir -p "$(APP_DIR)/Contents/MacOS"
	cp "$(RELEASE_DIR)/$(APP_NAME)" "$(APP_DIR)/Contents/MacOS/$(APP_NAME)"
	cp packaging/Info.plist "$(APP_DIR)/Contents/Info.plist"
	mkdir -p "$(APP_DIR)/Contents/Resources"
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
	@true
	@if command -v codesign >/dev/null 2>&1; then \
		codesign --force --sign - "$(APP_DIR)" >/dev/null 2>&1 || true; \
	fi
	@echo "Built $(APP_DIR)"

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
	rm -rf .build
