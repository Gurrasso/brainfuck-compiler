rm -rf bin
mkdir bin

if [ "$1" = "release" ]; then
	odin build src -out:bin/bf -debug -o:speed -no-bounds-check
else
	odin build src -out:bin/bf -debug
fi
