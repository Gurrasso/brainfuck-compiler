rm -rf bin
mkdir bin

if [ "$1" = "release" ]; then
	odin build src -out:bin/bfc -o:speed -no-bounds-check -extra-linker-flags="/usr/lib/llvm22/lib/libLLVM.so"
else
	odin build src -out:bin/bfc -debug -extra-linker-flags="/usr/lib/llvm22/lib/libLLVM.so"
fi
