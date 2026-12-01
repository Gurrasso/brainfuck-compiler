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
	
	return output_data, .NONE
}

has_file_suffix :: proc(filename: string, suffix: cstring) -> bool{
	filename := string(filename)
	suffix := string(suffix)

	return strings.has_suffix(filename, suffix)
}
