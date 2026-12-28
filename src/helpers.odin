package main

import "core:os"
import "core:strings"
import "core:path/filepath"
import "core:fmt"

Color :: struct {
	reset, dim, yellow, cyan, red, green: string
}

colors :: Color{
	reset  = "\x1b[0m",
	dim    = "\x1b[90m",
	yellow = "\x1b[33m",
	cyan   = "\x1b[36m",
	red		 = "\x1b[31m",
	green	 = "\x1b[32m",
}


// ======================
//         FILES
// ======================

File_Data :: string

load_file :: proc(filepath: string) -> (file_data: File_Data, err: Error){
	if !has_file_suffix(filepath, "bf", "b") do return "", .Not_Valid_Bf_File

	data, read_err := os.read_entire_file(filepath, context.allocator)
	// Delete the data slice
	defer delete(data)
	
	if read_err != nil {
		// could not read file

		return "", .File_Read_Failed 
	}


	output_data := strings.clone(File_Data(data))
	
	return output_data, nil
}

has_file_suffix :: proc(filename: string, suffixes: ..cstring) -> bool{
	for suffix in suffixes{
		filename := string(filename)
		suffix := string(suffix)

		if strings.has_suffix(filename, suffix) do return true
	}

	return false
}

create_out_dir :: proc(output_path: string) -> Codegen_Error{
	output_dir := filepath.dir(output_path)
	if output_dir != "" && output_dir != "." {
		if mk_err := os.make_directory_all(output_dir); mk_err != nil {
			return {
				kind = .Output_Dir_Create_Failed,
				err_message = fmt.tprintf("%v (%v)", output_dir, mk_err),
			}
		}
	}
	
	return {}
}

// =======================
//         ERRORS
// =======================

// Print the error to stderr with some nice formatting
print_lexer_error :: proc(file_data: File_Data, err: Lexer_Error){
	line, line_pos := find_line_count(file_data, err.position)

	fmt.eprintln(colors.red, "ERROR:", colors.reset, tokenize_error_message(err, line))

	// Print expression
	fmt.eprintln(" ", get_line(file_data, line))

	// Print caret
	fmt.eprintln(strings.repeat(" ", line_pos+1), "^")
}

// Get the error message depending on the error
tokenize_error_message :: proc(err: Lexer_Error, line: int) -> string{
	#partial switch err.kind{
	case .None:
		return fmt.tprintf("No Error at character '%v' on line %v", err.char, line)
	case .Invalid_Char:
		return fmt.tprintf("Invalid character '%v' on line %v", err.char, line)
	case .Nil_Token_Type:
		return fmt.tprintf("Nil token type when tokenizing character '%v' on line %v", err.char, line)
	case:
		return "Unknown tokenizer error"
	}
}

find_line_count :: proc(file_data: File_Data, pos: int) -> (int, int){
	if pos > len(file_data)-1 do panic(fmt.tprintf("Tried to reach pos out of bounds range 0..<%v, got %v", len(file_data), pos))

	line: int = 1 // Line count starts at 1
	line_pos: int = -1 // -1 to account for pos 0 being the first pos
	for i in 0..=pos{
		if file_data[i] == '\n' {
			line += 1
			line_pos = -1
		} else do line_pos += 1
	}

	return line, line_pos
}

get_line :: proc(file_data: File_Data, line:int) -> string{
	lines := strings.split_lines(file_data)
	if line > len(lines) do panic(fmt.tprintf("Tried to get line out of bounds range 0..<%v, got %v", len(lines), line))
	return lines[line-1]
}

print_parser_error :: proc(file_data: File_Data, err: Parser_Error){
	line, line_pos := find_line_count(file_data, err.position)

	fmt.eprintln(colors.red, "ERROR:", colors.reset, parser_error_message(err, line))

	// Print expression
	fmt.eprintln(" ", get_line(file_data, line))

	// Print caret
	fmt.eprintln(strings.repeat(" ", line_pos+1), "^")
}

// Get the error message depending on the error
parser_error_message :: proc(err: Parser_Error, line: int) -> string{
	#partial switch err.kind{
	case .None:
		return fmt.tprintf("No Error at character '%v' on line %v", err.char, line)
	case .Invalid_Token_Type:
		return fmt.tprintf("Invalid token type from character '%v' on line %v", err.char, line)
	case .No_Closing_Bracket:
		return fmt.tprintf("No closing bracket found for '%v' on line %v", err.char, line)
	case:
		return "Unknown parser error"
	}
}

print_codegen_error :: proc(file_data: File_Data, err: Codegen_Error){
	line, line_pos := find_line_count(file_data, err.position)

	fmt.eprintln(colors.red, "ERROR:", colors.reset, codegen_error_message(err, line))

	if err.llvm_message == "" && err.err_message == ""{
		// Print expression
		fmt.eprintln(" ", get_line(file_data, line))

		// Print caret
		fmt.eprintln(strings.repeat(" ", line_pos+1), "^")
	}
}

// Get the error message depending on the error
codegen_error_message :: proc(err: Codegen_Error, line: int) -> string{
	#partial switch err.kind{
	case .None:
		return fmt.tprintf("No Error at node '%v' on line %v", err.node_kind, line)
	case .Invalid_Node_Type:
		return fmt.tprintf("Invalid node type from node '%v' on line %v", err.node_kind, line)
	case .LLVM_Failed_Verify_Module, .LLVM_Failed_Print_Module, .LLVM_Failed_Passes, .LLVM_Failed_Emit_Object, .LLVM_Failed_Target:
		return fmt.tprint("LLVM error thrown:", err.llvm_message)
	case .Linking_Error_Message:
		return fmt.tprintf("Linking error thrown: %v", err.err_message)
	case .Linking_Error_Unknown:
		return fmt.tprintf("Unknown linking error thrown")
	case .Output_Dir_Create_Failed:
		return fmt.tprintf("Failed to create output directory: %v", err.err_message)
	case .Invalid_Build_Mode:
		return fmt.tprintf("Invalid build mode in compile_ast")
	case:
		return "Unknown codegen error"
	}
}
