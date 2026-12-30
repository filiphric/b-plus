BLOOD ?= $(shell command -v blood 2>/dev/null || echo $(HOME)/.blood/bin/blood)
PREFIX ?= $(HOME)/.local
OS := $(shell uname -s | tr '[:upper:]' '[:lower:]')
ARCH := $(subst x86_64,x64,$(subst aarch64,arm64,$(shell uname -m)))
PLATFORM := $(OS)-$(ARCH)
# The test runner window is built on macOS only.
VIEWER := $(if $(filter darwin,$(OS)),viewer)

.PHONY: build viewer deps test lint install dist npm ui ui-build ui-setup

# The packages package.lock pins, which a fresh clone does not have yet.
deps:
	@$(BLOOD) pkg fetch

build: deps
	@mkdir -p bin
	$(BLOOD) build bpcli.main -o bin/b-plus

viewer: deps
	@mkdir -p bin
	$(BLOOD) build viewer.main -o bin/b-plus-ui

test: deps
	$(BLOOD) test

lint: deps
	$(BLOOD) check
	$(BLOOD) lint bplus cli trace recorder e2e viewer demo

# b-plus, its test runner window and the framework tests build against. Old
# files go first: macOS kills a program overwritten in place.
install: build $(VIEWER)
	sh scripts/package.sh dist/install
	mkdir -p $(PREFIX)/bin $(PREFIX)/lib
	rm -f $(PREFIX)/bin/b-plus $(PREFIX)/bin/b-plus-ui
	cp dist/install/bin/* $(PREFIX)/bin/
	[ -e $(PREFIX)/bin/bp ] && [ ! -L $(PREFIX)/bin/bp ] || ln -sf b-plus $(PREFIX)/bin/bp
	rm -rf $(PREFIX)/lib/b-plus
	cp -R dist/install/lib $(PREFIX)/lib/b-plus

# A release archive for this machine, which install.sh and `make npm` use.
dist: build $(VIEWER)
	rm -rf dist/b-plus-$(PLATFORM) dist/b-plus-$(PLATFORM).tar.gz
	sh scripts/package.sh dist/b-plus-$(PLATFORM)
	tar -czf dist/b-plus-$(PLATFORM).tar.gz -C dist b-plus-$(PLATFORM)

# The npm package, from the archives in dist/.
npm:
	sh scripts/npm.sh

# The test runner window with its demo tests, see CONTRIBUTING.md.
ui: ui-build
	./scripts/ui.sh

ui-build: viewer
	$(BLOOD) build demo.main -o bin/demo

ui-setup: build ui-build
	./scripts/setup.sh
