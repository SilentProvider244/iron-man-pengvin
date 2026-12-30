#!/bin/bash
# Builds libvironman.so and fills an unpacked release. Usage: ./build.sh PATH/TO/vironman  (needs gcc, FreeType headers, Vulkan headers)
set -e; cd "$(dirname "$0")"; Z=$(realpath "${1:?folder of the unpacked release}"); cd src/vironman-port/mod
gcc -std=gnu2x -shared -fPIC -fvisibility=hidden -O1 -fno-strict-aliasing -w $(pkg-config --cflags freetype2) -Wl,-z,noexecstack -Wl,--no-undefined -o "$Z/libvironman.so" vironman.c -lpthread -ldl -lm
strip "$Z/libvironman.so"; echo "done: $Z/libvironman.so"
