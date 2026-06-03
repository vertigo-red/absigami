.PHONY: all clean build install run lint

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
