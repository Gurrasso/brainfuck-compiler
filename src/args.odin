package main

import "core:os"
import "core:log"
import "core:fmt"
import "core:strings"
import "core:strconv"
import "core:mem"

// ============
//   GET ARGS
// ============

Flags :: enum{
	help,
	version,
}

Flag_info :: struct {
	flag: string,
	early_exit: bool,
	action: proc(),
	desc: string, // A string to describe the flag
}

flag_table : [Flags]Flag_info = {
	.help = {
		"--help",
		true,
		proc(){
			fmt.println(get_help_message())
		},
		"Prints this help message"
	},
	.version = {
		"--version",
		true,
		proc(){
			fmt.println("Version:", VERSION)
		},
		"Prints the version"
	},
}

triggered_flags : [Flags]bool = {}

handle_args :: proc() -> (bf_path: string, should_run: bool){

	args: []string
	args = os.args[1:]

	// Checks if args is empty
	if len(args) == 0 do return "", false

	// TODO: Maybe we want to delete args to clear memory?

	output: string

	in_path: int

	// Check if this arg is a flag
	outer: for arg in args {
		// Check if this arg is a flag
		for info, flag_enum in flag_table {
			if arg == info.flag {
				in_path += 1
				triggered_flags[flag_enum] = true
				if info.action != nil do info.action()

				if info.early_exit {
					return output, false
				}
				continue outer
			}
		}

		// Not a flag, part of expression
		if in_path < 2 do in_path += in_path == 0 ? 1 : 0
		else do continue
		if output == "" {
			output = arg
		} else {
			output = strings.join({output, arg}, " ")
		}
	}

	return output, true
}

// Checks if a flag or one of multiple flags is present
flag_is_present :: proc(flags: ..Flags) -> bool{
	for flag in flags do if triggered_flags[flag] do return true 
	
	return false
}



// Creates a help message string
get_help_message :: proc() -> string{
	help_string: string = ""

	// Debug mode disclaimer
	if ODIN_DEBUG do help_string = strings.concatenate({help_string, colors.yellow, "[PLEASE NOTE]: This executable was built in debug mode which means it will print additional debug data", colors.reset, "\n\n"}, context.temp_allocator)

	// Usage

	// Get the exe name by looking in the first arg of os.args
	exe_name := os.args[0]

	exe_name = exe_name[strings.last_index_any(exe_name, "/\\")+1:]

	help_string = strings.concatenate({help_string, "Usage: ", exe_name, " <expression> [options...]"}, context.temp_allocator)

	// Flags explanation
	longest_flag: int

	// Find longest flag name
	for info in flag_table do longest_flag = len(info.flag) > longest_flag ? len(info.flag) : longest_flag

	for info in flag_table{
		padding := longest_flag - len(info.flag) + 4

		help_string = strings.concatenate({help_string, "\n  ", info.flag, strings.repeat(" ", padding), info.desc}, context.temp_allocator)
	}

	return help_string
}
