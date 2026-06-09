PREFIX = $(or $(patsubst %,/usr,$(RPM_BUILD_ROOT)),/usr/local)
DATADIR = $(PREFIX)/share

.PHONY: all clean build install run lint release

all: clean build

clean:
	rm -rf build

build:
	cmake -B build -DCMAKE_INSTALL_PREFIX=$(PREFIX) -DCMAKE_SKIP_INSTALL_RPATH=ON -DPROJECT_VERSION_OVERRIDE=$(VERSION)
	cmake --build build

install:
	cmake --install build
	install -Dm644 audiobookshelf.svg $(DESTDIR)$(DATADIR)/icons/hicolor/scalable/apps/absigami.svg
	install -Dm644 absigami.desktop $(DESTDIR)$(DATADIR)/applications/absigami.desktop

run:
	./build/absigami

lint:
	cpplint --filter=-build/include_subdir,-build/include_order ./src/*.{cpp,h}

release:
	@echo "Previous version: $$(git tag | sort --version-sort | tail -n 2 | head -n 1)"; \
	read -p "New version: " v; \
	git tag -a "v$$v" -m "Release v$$v" && \
	git push origin "v$$v" && \
	echo "Created and pushed tag v$$v"
