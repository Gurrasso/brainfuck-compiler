package main

import "core:fmt"

VERSION :: "-"

Error :: enum{
	NONE,

	INVALID_CHAR,

	NOT_VALID_BF_FILE,
	FILE_READ_FAILED,
}

main :: proc(){
	bf_path, should_run := handle_args()
	if !should_run do return

	fmt.println(bf_path)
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
