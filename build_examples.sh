echo "=== Building example applications ==="

bin/bfc tests/hello_world.bf build/hello_world --time 
bin/bfc tests/hello_world.bf build/unoptimized --time -O0 
bin/bfc tests/addition.bf build/addition --time

