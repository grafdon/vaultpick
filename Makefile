PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
SCRIPTS = vaultpick tests/run.sh tests/demo tests/env.sh tests/stubs/rbw tests/stubs/clipstub tests/stubs/opener \
	tests/stubs-fzf/fzf tests/stubs-time/date tests/release.sh \
	tools/screenshots/make tools/release tools/check-commits

.PHONY: install uninstall test lint check release screenshots

install:
	install -d "$(DESTDIR)$(BINDIR)"
	install -m 755 vaultpick "$(DESTDIR)$(BINDIR)/vaultpick"

uninstall:
	rm -f "$(DESTDIR)$(BINDIR)/vaultpick"

test:
	sh tests/run.sh
	python3 tests/e2e.py
	sh tests/release.sh

lint:
	shellcheck $(SCRIPTS)

check: lint test

# shows the next version and its notes; tools/release --apply makes it
release:
	tools/release

screenshots:
	tools/screenshots/make
