APP_NAME := Quotaful
BUNDLE   := .build/$(APP_NAME).app
CONFIG   := $(HOME)/Library/Application Support/Quotaful/config.json

.PHONY: help build test bundle run install open-config clean

help:
	@echo "make build        Compile the release binary"
	@echo "make test         Run the test suite"
	@echo "make bundle       Assemble the ad-hoc signed .app bundle"
	@echo "make run          Build, bundle and launch"
	@echo "make install      Copy the bundle to /Applications"
	@echo "make open-config  Reveal the configuration file"
	@echo "make clean        Remove build artifacts"

build:
	swift build -c release

test:
	swift run -c debug QuotafulChecks

bundle: build
	rm -rf "$(BUNDLE)"
	mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources"
	cp .build/release/$(APP_NAME) "$(BUNDLE)/Contents/MacOS/$(APP_NAME)"
	cp Resources/Info.plist "$(BUNDLE)/Contents/Info.plist"
	cp -R assets/icons "$(BUNDLE)/Contents/Resources/Icons"
	codesign --force --sign - "$(BUNDLE)"
	@echo "Bundled: $(BUNDLE)"

run: bundle
	open "$(BUNDLE)"

install: bundle
	rm -rf "/Applications/$(APP_NAME).app"
	cp -R "$(BUNDLE)" "/Applications/"

open-config:
	@mkdir -p "$$(dirname "$(CONFIG)")"
	@[ -f "$(CONFIG)" ] && open -R "$(CONFIG)" || echo "Config will be created on first launch: $(CONFIG)"

clean:
	swift package clean
	rm -rf .build
