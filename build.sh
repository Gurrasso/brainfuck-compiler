rm -rf bin
mkdir bin

if [ "$1" = "release" ]; then
	odin build src -out:bin/bfc -o:speed -no-bounds-check
else
	odin build src -out:bin/bfc -debug
fi
