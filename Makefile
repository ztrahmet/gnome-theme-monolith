NAME := Monolith

.PHONY: all fetch build check dev dev-release install uninstall dist preview clean distclean

all: build

fetch:
	@tools/fetch-upstream.sh

build: | vendor
	@tools/build.sh

vendor:
	@tools/fetch-upstream.sh

check: build
	@tools/check.sh

dev:
	@tools/dev-setup.sh

dev-release:
	@tools/dev-setup.sh --archive

dist: build
	@tools/package.sh

preview: build
	@tools/preview.sh

install: build
	@tools/dev-setup.sh --no-build --skip-check

uninstall:
	@./install.sh --uninstall

clean:
	@rm -rf build dist

distclean: clean
	@rm -rf vendor
