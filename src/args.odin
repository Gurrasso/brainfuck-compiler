package main

import "core:flags"
import "core:fmt"
import "core:os"
import "core:path/filepath"

Options :: struct {
	version: bool   `args:"short=v" usage:"Prints the version."`,
	bf_path: string `args:"pos=0,short=p" usage:"Path to brainfuck source file (.bf)."`,
	output: string  `args:"pos=1,short=o" usage:"Output path for generated binary."`,
}

DEBUG_DISCLAIMER :: "[PLEASE NOTE]: This executable was built in debug mode"

// handle_args parses CLI arguments using core:flags.
// Returns the brainfuck file path and whether execution should continue.
handle_args :: proc() -> (bf_path_rel: string, output_path_rel: string, should_run: bool) {
	opt: Options
	style := flags.Parsing_Style.Unix

	args: []string = os.args[1:] if len(os.args) > 1 else {}
	program := filepath.base(os.args[0]) if len(os.args) > 0 else "bfc"

	err := flags.parse(&opt, args, style)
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
			flags.write_usage(stderr, typeid_of(Options), program, style)
			fmt.wprintln(stderr)
		}

		flags.print_errors(typeid_of(Options), err, program, style)
		return "", "", false
	}

	if opt.version {
		fmt.println("Version:", VERSION)
		return "", "", false
	}

	if opt.bf_path == "" {
		stderr := os.to_stream(os.stderr)
		if ODIN_DEBUG {
			fmt.wprintln(stderr, colors.yellow, DEBUG_DISCLAIMER, colors.reset)
			fmt.wprintln(stderr)
		}
		flags.write_usage(stderr, typeid_of(Options), program, style)
		return "", "", false
	}

	if opt.output == "" do opt.output = filepath.short_stem(opt.bf_path)

	return opt.bf_path, opt.output, true
}
