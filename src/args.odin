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

Options :: struct{
	bf_path: string,
	out: string,
	build_mode: Build_Mode,
	time: bool,
}

Flags :: struct {
		version: bool   `args:"short=v" usage:"Prints the version."`,
		bf_path: string `args:"pos=0,short=p" usage:"Path to brainfuck source file (.bf/.b)."`,
		out: string  `args:"pos=1" usage:"Output path for generated file."`,
		mode: string `args:"name=mode" usage:"Sets the build mode (exe, obj, asm, llvm-ir). Default: exe."`,
		time: bool `usage:"Prints the compile-time"`,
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


	return {
		raw.bf_path,
		raw.out,
		mode,
		raw.time
	}, true
}
