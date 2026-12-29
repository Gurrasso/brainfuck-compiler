# brainfuck-compiler

A small Brainfuck compiler written in [Odin](https://odin-lang.org/), using the LLVM C API to generate and optimize native executables.

> Status: work in progress.

## Features

- Compiles Brainfuck source (`.bf`/`.b`) to a native executable
- Uses LLVM for IR generation, verification, optimization (`default<O0>`–`default<O3>`), and object/assembly emission
- Configurable optimization level with `-O` / `--optimization` (default: `O3`)
- Selectable output with `--mode`: executable, object file, assembly, or LLVM IR
- Optional compile-time reporting with `--time`
- Supports the standard Brainfuck instructions: `> < + - . , [ ]`
- Ignores whitespace
- Supports `//` and `/* */` comments in source files
- Uses a 30,000-cell tape initialized to zero (`calloc`)
- Creates the output directory automatically if needed

## Requirements

### Common

- [Odin](https://odin-lang.org/) compiler
- LLVM (development libraries)
- A C toolchain/linker driver available in `PATH`
  - Linux/macOS: `cc`
  - Windows: `clang`
- Git (to fetch the LLVM bindings submodule)

### LLVM / toolchain notes

This project uses [shiver-language/llvm-bind](https://github.com/shiver-language/llvm-bind) as a git submodule (`src/llvm-bind`) for Odin LLVM C API bindings.

The provided build scripts are intentionally simple and may need adjustment for your system:

- **Linux (`build.sh`)** currently links against a hardcoded LLVM 22 library path:
  ```sh
  -extra-linker-flags="/usr/lib/llvm22/lib/libLLVM.so"
  ```
  If your LLVM version or install location is different, update this path in `build.sh`.
- **Windows (`build.bat`)** builds with Odin and imports the LLVM C library from `src/llvm-bind/llvm-install/lib/LLVM-C.lib` (see `src/llvm_bind.odin`). This follows the `llvm-bind` submodule's Windows convention: place the extracted LLVM archive as `llvm-install/` in the root of the bindings project (`src/llvm-bind/`). The final executable is linked using `clang`.
- **macOS** can use `build.sh` as a starting point, but the Linux-specific `libLLVM.so` path will likely need to be changed to match your local LLVM installation (for example a Homebrew LLVM `.dylib` path).

Supported target architectures (native target initialization): **x86_64** and **arm64**.

## Getting the source

Clone with submodules:

```sh
git clone --recurse-submodules https://github.com/Gurrasso/brainfuck-compiler.git
cd brainfuck-compiler
```

If you already cloned without submodules:

```sh
git submodule update --init --recursive
```

## Building

### Linux

```sh
./build.sh         # debug build
./build.sh release # optimized Odin build (-o:speed -no-bounds-check)
```

Output:
- `bin/bfc`

Notes:
- `build.sh` assumes LLVM 22 is installed at `/usr/lib/llvm22/lib/libLLVM.so`.
- Change the `-extra-linker-flags` value in `build.sh` if your system uses a different LLVM path.

### Windows

```bat
build.bat
build.bat release
```

Output:
- `bin\bfc.exe`

Notes:
- Place an extracted LLVM installation in `src/llvm-bind/llvm-install/` so that `src/llvm-bind/llvm-install/lib/LLVM-C.lib` exists. This matches the `shiver-language/llvm-bind` Windows setup (the archive is extracted/renamed to `llvm-install` in the bindings project root; do not place it in the project that imports the bindings).
- Make sure `clang` is installed and available in `PATH` (used for linking the generated object).

### macOS

The repository includes `build.sh`, but it currently contains a Linux-specific LLVM linker flag. Update that flag for your LLVM installation, then run:

```sh
./build.sh
```

## Usage

```text
bfc [options] <bf_path> [out]
bfc -v | --version
bfc -h | --help
```

- `bf_path` (`-p`): path to a Brainfuck source file (must end with `.bf` or `.b`)
- `out` (`-o`): optional output name/path (defaults to the input file stem)
- `--mode <mode>`: sets the output type (case-insensitive, default: `exe`)
- `-O <level>`, `--optimization <level>`: sets the LLVM optimization level (default: `O3`)
- `--time`: prints the compile time after a successful build
- `-v`, `--version`: prints the version
- `-h`, `--help`: prints usage/flag help

### Build modes

| `--mode` value | Output |
| --- | --- |
| `exe` (default) | Native executable (`<out>`, with `.exe` appended on Windows if no extension is given); the intermediate object file is removed |
| `obj` / `object` | Native object file: `<out>.o` on Linux/macOS, `<out>.obj` on Windows |
| `asm` / `assembly` / `assembler` | Native assembly: `<out>.s` |
| `llvm-ir` / `llvm` | Optimized LLVM IR text (`<out>.ll`) |

All modes run LLVM verification and the selected optimization passes before emitting output. Only `exe` invokes the system linker.

### Optimization levels

`-O` / `--optimization` accepts `0`–`3` (or `O0`–`O3`, case-insensitive for the `O` prefix) and maps to LLVM's `default<O<n>>` pass pipeline:

| `-O` value | LLVM passes |
| --- | --- |
| `0` / `O0` | `default<O0>` (no optimization) |
| `1` / `O1` | `default<O1>` |
| `2` / `O2` | `default<O2>` |
| `3` / `O3` (default) | `default<O3>` |

Both `-O 2` and `-O2` work; an invalid level prints an error and usage.

### Examples

Linux/macOS:

```sh
./bin/bfc tests/hello_world.bf
./hello_world
```

```sh
./bin/bfc tests/hello_world.bf build/hello --time
./build/hello
```

```sh
./bin/bfc tests/hello_world.bf build/hello --mode obj   # build/hello.o
./bin/bfc tests/hello_world.bf build/hello --mode asm   # build/hello.s
./bin/bfc tests/hello_world.bf build/hello --mode llvm-ir -O 2 --time
./bin/bfc tests/hello_world.bf build/unoptimized -O0
```

Windows:

```bat
bin\bfc.exe tests\hello_world.bf
hello_world.exe
```

```bat
bin\bfc.exe tests\hello_world.bf build\hello --time
bin\bfc.exe tests\hello_world.bf build\hello --mode obj
```

### Example scripts

Convenience scripts build the sample programs in `tests/` with `--time` (build the compiler first: `./build.sh` on Linux/macOS, `build.bat` on Windows):

Linux/macOS:

```sh
./build_examples.sh    # compiles tests/hello_world.bf and tests/addition.bf into build/
./benchmark_dbfi.sh    # compiles tests/dbfi.bf and runs a small timed dbfi benchmark
```

Windows:

```bat
build_examples.bat     # compiles tests\hello_world.bf and tests\addition.bf into build\ (stops on first failure)
```

## How it works

The compiler pipeline is:

1. **Read source** - loads the `.bf`/`.b` input file
2. **Lex** - tokenizes Brainfuck commands (and skips whitespace/comments)
3. **Parse** - builds an AST, with loops represented as nested nodes
4. **Codegen** - emits LLVM IR for the program
5. **Verify & optimize** - verifies the LLVM module and runs `default<O<n>>` passes based on `-O` (`O3` by default)
6. **Emit output** - depending on `--mode`, writes an object file (`.o`/`.obj`), assembly (`.s`), or LLVM IR text (`.ll`); creating the output directory if needed
7. **Link** - in `exe` mode, invokes the system linker driver to produce the final executable and removes the temporary object file

At runtime, the generated program:
- allocates a tape of 30,000 bytes with `calloc`
- uses a moving pointer into that tape
- calls `putchar`/`getchar` for `.` and `,`

## Platform differences

- **Linker command**
  - Linux/macOS: `cc <obj> -o <out>`
  - Windows: `clang <obj> -o <out>.exe`
- **Object file extension**
  - Linux/macOS: `.o`
  - Windows: `.obj`
- **LLVM library imported by Odin** (`src/llvm_bind.odin`)
  - Linux/macOS: `system:LLVM`
  - Windows: `llvm-bind/llvm-install/lib/LLVM-C.lib` (bundled inside the `src/llvm-bind` submodule, per the bindings' Windows convention)
- **Build script behavior**
  - `build.sh` passes an explicit LLVM shared library path (`/usr/lib/llvm22/lib/libLLVM.so`)
  - `build.bat` does not pass an explicit LLVM linker path

## Project structure

```text
.
├── src/
│   ├── main.odin        # Lexer, parser, LLVM codegen, linking
│   ├── args.odin        # CLI argument handling
│   ├── helpers.odin     # File loading and error formatting
│   ├── llvm_bind.odin   # LLVM library import + native target initialization
│   └── llvm-bind/       # LLVM C API bindings (git submodule)
├── tests/               # Example Brainfuck programs
├── build_examples.sh    # Builds example programs into build/ (Linux/macOS)
├── build_examples.bat   # Builds example programs into build\ (Windows)
├── benchmark_dbfi.sh    # Builds and runs a small dbfi benchmark
├── build.sh             # Linux/macOS build script
├── build.bat            # Windows build script
└── LICENSE
```

## Notes / limitations

- This is an early/WIP compiler.
- The version flag currently reports `Version: -`.
- Only files ending in `.bf` or `.b` are accepted.
- The lexer currently reports an error for unknown/non-command characters (except whitespace and supported comments).
- Debug builds print a disclaimer when invoked with no arguments or `--help`.
- The Linux build script is pinned to an LLVM 22 path and may need editing on other systems.

## License

Distributed under the MIT License. See [LICENSE](./LICENSE).
