package main

import "core:os"
import "core:strings"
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


// ---------------------------
//         LOAD FILES
// ---------------------------

File_data :: string

load_file :: proc(filepath: string) -> (file_data: File_data, err: Error){
	if !has_file_suffix(filepath, "bf") do return "", .NOT_VALID_BF_FILE

	data, read_err := os.read_entire_file(filepath, context.allocator)
	// Delete the data slice
	defer delete(data)
	
	if read_err != nil {
		// could not read file

		return "", .FILE_READ_FAILED 
	}


	output_data := strings.clone(File_data(data))
	
	return output_data, nil
}

has_file_suffix :: proc(filename: string, suffix: cstring) -> bool{
	filename := string(filename)
	suffix := string(suffix)

	return strings.has_suffix(filename, suffix)
}

// -----------------------
//         ERRORS
// -----------------------

// Print the error to stderr with some nice formatting
print_lexer_error :: proc(file_data: File_data, err: Lexer_error){
	line := find_line_count(file_data, err.position)

	fmt.eprintln(colors.red, "ERROR:", colors.reset, tokenize_error_message(err, line))

	// Print expression
	fmt.eprintln(" ", get_line(file_data, line))

	// Print caret
	fmt.eprintln(strings.repeat(" ", err.position+1), "^")
}

// Get the error message depending on the error
tokenize_error_message :: proc(err: Lexer_error, line: int) -> string{
	#partial switch err.kind{
	case .NONE:
		return fmt.tprintf("No Error at character '%v' on line %v", err.char, line)
	case .INVALID_CHAR:
		return fmt.tprintf("Invalid character '%v' on line %v", err.char, line)
	case .NIL_TOKEN_TYPE:
		return fmt.tprintf("Nil token type when tokenizing character '%v' on line %v", err.char, line)
	case:
		return "Unknown tokenizer error"
	}
}

find_line_count :: proc(file_data: File_data, pos: int) -> int{
	line: int = 1
	for i in 0..=pos{
		if file_data[i] == '\n' do line += 1
	}

	return line
}

get_line :: proc(file_data: File_data, line:int) -> string{
	return strings.split_lines(file_data)[line-1]
}
