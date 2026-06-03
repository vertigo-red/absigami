.PHONY: all clean build run

all: clean build

clean:
	rm -rf build

build:
	cmake -B build
	cmake --build build

run:
	./build/absigami
