PREFIX = $(or $(patsubst %,/usr,$(RPM_BUILD_ROOT)),/usr/local)
DATADIR = $(PREFIX)/share

.PHONY: all clean build install run lint release check-ci update-translations compdb

all: label lint build

clean:
	rm -rf build

build:
	cmake -B build -DCMAKE_INSTALL_PREFIX=$(PREFIX) -DCMAKE_SKIP_INSTALL_RPATH=ON -DPROJECT_VERSION_OVERRIDE=$(VERSION)
	cmake --build build

compdb:
	cmake -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
	ln -sf ./build/compile_commands.json ./compile_commands.json

install:
	cmake --install build
	install -Dm644 resources/absigami.svg $(DESTDIR)$(DATADIR)/icons/hicolor/scalable/apps/absigami.svg
	install -Dm644 resources/absigami.desktop $(DESTDIR)$(DATADIR)/applications/absigami.desktop

run:
	./build/absigami

lint:
	find ./src -name '*.cpp' -o -name '*.h' | xargs cpplint --filter=-build/include_subdir,-build/include_order

check-ci: clean
	gcil -p

update-translations:
	cmake --build build --target absigami_lupdate

release:
	@echo "Previous version: $$(git tag | sort --version-sort | tail -n 1)"; \
	read -p "New version: " v; \
	git tag -a "$$v" -m "Release $$v" && \
	git push --follow-tags origin HEAD && \
	echo "Created and pushed tag $$v"

label:
	@echo ' ▄▄▄       ▄▄▄▄     ██████  ██▓  ▄████  ▄▄▄       ███▄ ▄███▓ ██▓'
	@echo '▒████▄    ▓█████▄ ▒██    ▒ ▓██▒ ██▒ ▀█▒▒████▄    ▓██▒▀█▀ ██▒▓██▒'
	@echo '▒██  ▀█▄  ▒██▒ ▄██░ ▓██▄   ▒██▒▒██░▄▄▄░▒██  ▀█▄  ▓██    ▓██░▒██▒'
	@echo '░██▄▄▄▄██ ▒██░█▀    ▒   ██▒░██░░▓█  ██▓░██▄▄▄▄██ ▒██    ▒██ ░██░'
	@echo ' ▓█   ▓██▒░▓█  ▀█▓▒██████▒▒░██░░▒▓███▀▒ ▓█   ▓██▒▒██▒   ░██▒░██░'
	@echo ' ▒▒   ▓▒█░░▒▓███▀▒▒ ▒▓▒ ▒ ░░▓   ░▒   ▒  ▒▒   ▓▒█░░ ▒░   ░  ░░▓  '
	@echo '  ▒   ▒▒ ░▒░▒   ░ ░ ░▒  ░ ░ ▒ ░  ░   ░   ▒   ▒▒ ░░  ░      ░ ▒ ░'
	@echo '  ░   ▒    ░    ░ ░  ░  ░   ▒ ░░ ░   ░   ░   ▒   ░      ░    ▒ ░'
	@echo '      ░  ░ ░            ░   ░        ░       ░  ░       ░    ░  '
	@echo '                ░                                               '

