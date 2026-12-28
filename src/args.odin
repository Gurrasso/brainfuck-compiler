package main

import "core:flags"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:path/filepath"

Build_Mode :: enum{
	Exe,
	Asm,
	Obj,
	LLVM_IR,
}

Optimization_Level :: enum{
	O0,
	O1,
	O2,
	O3,
}

Options :: struct{
	bf_path: string,
	out: string,
	build_mode: Build_Mode,
	time: bool,
	optimization: Optimization_Level,
}

Flags :: struct {
		version: bool   `args:"short=v" usage:"Prints the version."`,
		bf_path: string `args:"pos=0,short=p" usage:"Path to brainfuck source file (.bf/.b)."`,
		out: string  `args:"pos=1,short=o" usage:"Output path for generated file."`,
		mode: string `args:"name=mode" usage:"Sets the build mode (exe, obj, asm, llvm-ir). Default: exe."`,
		optimization: string `args:"name=optimization,short=O" usage:"Sets the optimization level (0, 1, 2, 3). Default: O3."`,
		time: bool `usage:"Prints the compile-time."`,
	}

DEBUG_DISCLAIMER :: "[PLEASE NOTE]: This executable was built in debug mode"

// handle_args parses CLI arguments using core:flags.
handle_args :: proc() -> (opt: Options, should_run: bool) {
	style := flags.Parsing_Style.Unix

	raw: Flags

	args: []string = os.args[1:] if len(os.args) > 1 else {}
	program := filepath.base(os.args[0]) if len(os.args) > 0 else "bfc"

	err := flags.parse(&raw, args, style)
	if err != nil {
		stderr := os.to_stream(os.stderr)
		stdout := os.to_stream(os.stdout)

		_, is_help := err.(flags.Help_Request)

		// Handle the debug disclaimer
		if ODIN_DEBUG && (len(args) == 0 || is_help) {
			out := stdout if is_help else stderr
			fmt.wprintln(out, colors.yellow, DEBUG_DISCLAIMER, colors.reset)
			fmt.wprintln(out)
		}

		// On missing/invalid args (not help), show usage before the error for discoverability.
		if len(args) == 0 && !is_help {
			flags.write_usage(stderr, typeid_of(Flags), program, style)
			fmt.wprintln(stderr)
		}

		flags.print_errors(typeid_of(Flags), err, program, style)
		return {}, false
	}

	if raw.version {
		fmt.println("Version:", VERSION)
		return {}, false
	}

	if raw.bf_path == "" {
		stderr := os.to_stream(os.stderr)
		if ODIN_DEBUG {
			fmt.wprintln(stderr, colors.yellow, DEBUG_DISCLAIMER, colors.reset)
			fmt.wprintln(stderr)
		}
		flags.write_usage(stderr, typeid_of(Flags), program, style)
		return {}, false
	}
	if raw.out == "" do raw.out = filepath.short_stem(raw.bf_path)

	mode: Build_Mode
	switch {
	case raw.mode == "", strings.equal_fold(raw.mode, "exe"):
		mode = .Exe
	case strings.equal_fold(raw.mode, "obj"), strings.equal_fold(raw.mode, "object"):
		mode = .Obj
	case strings.equal_fold(raw.mode, "asm"), strings.equal_fold(raw.mode, "assembly"), strings.equal_fold(raw.mode, "assembler"):
		mode = .Asm
	case strings.equal_fold(raw.mode, "llvm-ir"), strings.equal_fold(raw.mode, "llvm"):
		mode = .LLVM_IR
	case:
		stderr := os.to_stream(os.stderr)
		fmt.eprintfln("%sERROR:%s Invalid build mode '%s'.", colors.red, colors.reset, raw.mode)
		flags.write_usage(stderr, typeid_of(Flags), program, style)
		return {}, false
	}

	optimization: Optimization_Level
	switch {
	case raw.optimization == "", raw.optimization == "3", strings.equal_fold(raw.optimization, "O3"):
		optimization = .O3
	case raw.optimization == "0", strings.equal_fold(raw.optimization, "O0"):
		optimization = .O0
	case raw.optimization == "1", strings.equal_fold(raw.optimization, "O1"):
		optimization = .O1
	case raw.optimization == "2", strings.equal_fold(raw.optimization, "O2"):
		optimization = .O2
	case:
		stderr := os.to_stream(os.stderr)
		fmt.eprintfln("%sERROR:%s Invalid optimization level '%s'.", colors.red, colors.reset, raw.optimization)
		flags.write_usage(stderr, typeid_of(Flags), program, style)
		return {}, false
	}


	return {
		raw.bf_path,
		raw.out,
		mode,
		raw.time,
		optimization,
	}, true
}
