.PHONY: all clean build install run lint release

all: clean build

clean:
	rm -rf build

build:
	cmake -B build
	cmake --build build

install:
	cmake --install build

run:
	./build/absigami

lint:
	cpplint --filter=-build/include_subdir,-build/include_order ./src/*.{cpp,h}

release: lint build clean
	@read -p "Version: " v; \
	git tag -a "v$$v" -m "Release v$$v" && \
	echo "Created tag v$$v"
	git push
