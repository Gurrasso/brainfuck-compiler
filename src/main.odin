/*
												====TODO==== 

	Ignore all non valid characters and dont allow for comments?	
						(brainfuck actually doesnt handle comments 
						and usually just ignores all non valid 
						characters, can create issues if you for 
						example want to comment out code)
*/

package main

import "core:strings"
import "core:fmt"
import "core:os"
import "core:mem"

VERSION :: "-"

Error :: enum{
	NONE,

	INVALID_CHAR,
	NIL_TOKEN_TYPE,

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

	tokens, lexer_err := tokenize_bf(file_data)

	if lexer_err.kind != .NONE{
		print_lexer_error(file_data, lexer_err)
		return
	}

	for token in tokens{
		fmt.println(token.type)
	}
}

// ==========================
//           LEXER
// ==========================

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
	EOF,
}

Lexer :: struct{
	src: File_data,
	pos: int,
}

advance_rune :: proc(lexer: ^Lexer) -> (Token, Lexer_error){
	if lexer.pos > len(lexer.src) - 1 do return {.EOF, {}, lexer.pos}, {}

	token: Token = {}

	// skip whitespace
	if strings.is_ascii_space(lexer_peek(lexer)) {
		lexer.pos += 1
		return token, {}
	}

	switch lexer_peek(lexer){
	case '/':									// Skip comments
		if lexer_peek_next(lexer) == '/'{
			for {
				lexer.pos += 1
				if lexer_peek_next(lexer) == '\n' do break
			}
		}else if lexer_peek_next(lexer) == '*'{
			for { 			// TODO: Fix /* not ever finding a */ until EOF to throw an error 
				lexer.pos += 1
				if lexer_peek_next(lexer) == '*' && lexer_peek(lexer, 2) == '/' {
					lexer.pos += 2 // Skip */
					break
				}
			}
		}else{
			return token, {
				.INVALID_CHAR,
				lexer.pos,
				lexer_peek(lexer)
			}
		}
	case '>':
		token = {
			.PTR_INC,
			'>',
			lexer.pos
		}
	case '<':
		token = {
			.PTR_DEC,
			'<',
			lexer.pos
		}
	case '+':
		token = {
			.DATA_INC,
			'+',
			lexer.pos
		}
	case '-':
		token = {
			.DATA_DEC,
			'-',
			lexer.pos
		}
	case '.':
		token = {
			.PUT_CHAR,
			'.',
			lexer.pos
		}
	case ',':
		token = {
			.GET_CHAR,
			',',
			lexer.pos
		}
	case '[':
		token = {
			.LOOP_START,
			'[',
			lexer.pos
		}
	case ']':
		token = {
			.LOOP_END,
			']',
			lexer.pos
		}
	case:
		return token, {
			.INVALID_CHAR,
			lexer.pos,
			lexer_peek(lexer)
		}
	}

	lexer.pos += 1

	return token, {}
}

lexer_peek_next :: proc(lexer: ^Lexer) -> rune{
	return lexer_peek(lexer, 1)
}

lexer_peek :: proc(lexer: ^Lexer, offset: int = 0) -> rune{
	if lexer.pos+offset > len(lexer.src) - 1 do return {}

	else do return rune(lexer.src[lexer.pos+offset])
}

tokenize_bf :: proc(file_data: File_data) -> (Tokens, Lexer_error){
	tokens := make([dynamic]Token, 0)
	lexer: Lexer = {
		file_data,
		0,
	}

	for {
		next_token, err := advance_rune(&lexer)
		
		if err.kind != .NONE do return nil, err

		if next_token.type == .EOF do break

		if next_token.type != .NIL do append(&tokens, next_token)
	}

	return tokens[:], {}
}


// =========================
//          PARSER
// =========================

Parse_error :: struct{
	kind: Error,
	position: int,
	char: rune,
}

Parser :: struct{
	tokens: Tokens,
	pos: int,
	arena: mem.Dynamic_Arena,
}


