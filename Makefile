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
