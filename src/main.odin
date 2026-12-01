package main

import "core:fmt"
import "core:os"

VERSION :: "-"

Error :: enum{
	NONE,

	INVALID_CHAR,

	NOT_VALID_BF_FILE,
	FILE_READ_FAILED,
	GET_ABS_PATH_FAILED,
}

main :: proc(){
	bf_path_rel, should_run := handle_args()
	if !should_run do return

	bf_path_abs: string
	{
		err: os.Error
		bf_path_abs, err = os.get_absolute_path(bf_path_rel, context.temp_allocator)

		if err != nil{
			fmt.println(err)
			return
		}
	}

	file_data: File_data
	{
		err: Error
		file_data, err = load_file(bf_path_abs)

		if err != nil{
			fmt.println(err)
			return
		}
	}

	fmt.println(file_data)
}

// --------------------------
//           LEXER
// --------------------------

Lexer_error :: struct{
	kind: Error, // What type of error is it
	position: int, // Where in the code is the character causing the error
	char: rune, // Char that is causing the error 
}

Tokens :: []Token

// A tokens data
Token :: struct{
	type: Token_type,
	value: rune,
	pos: int,
}

// The type of a token
Token_type :: enum{
	NIL,

	PTR_INC,
	PTR_DEC,

	DATA_INC,
	DATA_DEC,

	PUT_CHAR,
	GET_CHAR,

	LOOP_START,
	LOOP_END,
}
