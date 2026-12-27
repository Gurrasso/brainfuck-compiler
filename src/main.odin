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
import "core:time"
import llvm "llvm-bind"

VERSION :: "-"

Error :: enum{
	None,

	Invalid_Char,
	Nil_Token_Type,

	Invalid_Token_Type,
	No_Closing_Bracket,

	Not_Valid_Bf_File,
	File_Read_Failed,
	Get_Abs_Path_Failed,
}

main :: proc(){
	start_time: time.Time
	if ODIN_DEBUG do start_time = time.now()

	defer free_all(context.temp_allocator)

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

	file_data: File_Data
	{
		err: Error
		file_data, err = load_file(bf_path_abs)

		if err != nil{
			fmt.println(err)
			return
		}
	}

	tokens: Tokens
	defer delete(tokens)
	{
		err: Lexer_Error
		tokens, err = tokenize_bf(file_data)

		if err.kind != .None{
			print_lexer_error(file_data, err)
			return
		}
	}

	ast: Ast
	defer delete(ast)
	{
		err: Parser_Error
		ast, err = parse_tokens(tokens)

		if err.kind != .None{
			print_parser_error(file_data, err)
			return
		}
	}

	if ODIN_DEBUG do fmt.println("Finished in", time.diff(start_time, time.now()))
}

// ==========================
//           LEXER
// ==========================

Lexer_Error :: struct{
	kind: Error, // What type of error is it
	position: int, // Where in the code is the character causing the error
	char: rune, // Char that is causing the error 
}

Tokens :: []Token

Token :: struct{
	type: Token_Type,
	value: rune,
	pos: int,
}

Token_Type :: enum{
	Nil,

	Ptr_Inc,
	Ptr_Dec,

	Data_Inc,
	Data_Dec,

	Put_Char,
	Get_Char,

	Loop_Start,
	Loop_End,
	EOF,
}

Lexer :: struct{
	src: File_Data,
	pos: int,
}

advance_rune :: proc(lexer: ^Lexer) -> (Token, Lexer_Error){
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
				.Invalid_Char,
				lexer.pos,
				lexer_peek(lexer)
			}
		}
	case '>':
		token = {
			.Ptr_Inc,
			'>',
			lexer.pos
		}
	case '<':
		token = {
			.Ptr_Dec,
			'<',
			lexer.pos
		}
	case '+':
		token = {
			.Data_Inc,
			'+',
			lexer.pos
		}
	case '-':
		token = {
			.Data_Dec,
			'-',
			lexer.pos
		}
	case '.':
		token = {
			.Put_Char,
			'.',
			lexer.pos
		}
	case ',':
		token = {
			.Get_Char,
			',',
			lexer.pos
		}
	case '[':
		token = {
			.Loop_Start,
			'[',
			lexer.pos
		}
	case ']':
		token = {
			.Loop_End,
			']',
			lexer.pos
		}
	case:
		return token, {
			.Invalid_Char,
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

tokenize_bf :: proc(file_data: File_Data) -> (Tokens, Lexer_Error){
	tokens := make([dynamic]Token, 0)
	lexer: Lexer = {
		file_data,
		0,
	}

	for {
		next_token, err := advance_rune(&lexer)
		
		if err.kind != .None do return nil, err

		if next_token.type == .EOF do break

		if next_token.type != .Nil do append(&tokens, next_token)
	}

	return tokens[:], {}
}


// =========================
//          PARSER
// =========================

Node_Kind :: enum {
	Nil,

	Ptr_Inc,
	Ptr_Dec,

	Data_Inc,
	Data_Dec,

	Put_Char,
	Get_Char,

	Loop,
	EOF,
}

Node :: struct {
	kind: Node_Kind,
	pos: int,     // from Token.pos, useful for error messages
	body: []Node,  // only used when kind == .Loop
}

Ast :: []Node

Parser_Error :: struct{
	kind: Error,
	position: int,
	char: rune,
}

Parser :: struct{
	tokens: Tokens,
	pos: int,
	arena: mem.Dynamic_Arena,
}

parse_tokens :: proc(tokens: Tokens) -> (Ast, Parser_Error){
	p := new(Parser)
	p^ = {
		tokens,
		0,
		{}
	}

	mem.dynamic_arena_init(&p.arena)
	defer{
		mem.dynamic_arena_destroy(&p.arena)
		free(p)
	}

	ast := new([dynamic]Node, mem.dynamic_arena_allocator(&p.arena))
	
	for {
		next_node, err := advance_token(p)

		if err.kind != .None do return nil, err

		if next_node.kind == .EOF do break

		append(ast, next_node)
	}

	return ast[:], {}
}

advance_token :: proc(p: ^Parser) -> (Node, Parser_Error){
	if p.pos > len(p.tokens) - 1 do return {.EOF, p.pos, {}}, {}

	node: Node
	
	token := parser_peek(p)
	#partial switch token.type{
	case .Ptr_Inc, .Ptr_Dec, .Data_Dec, .Data_Inc, .Get_Char, .Put_Char:
		node = {
			Node_Kind(token.type),
			token.pos,
			{}
		}
	case .Loop_Start:
		p.pos += 1
		body := new([dynamic]Node, mem.dynamic_arena_allocator(&p.arena))

		for {
			if parser_peek(p).type == .Loop_End{
				node = {
					.Loop,
					token.pos,
					body[:],
				}
				break
			}

			next_node, err := advance_token(p)

			if err.kind != .None do return {}, err

			if next_node.kind == .EOF do return {}, {
				.No_Closing_Bracket,
				token.pos,
				token.value,
			}
			
			append(body, next_node)
		}
	case: 
		return {}, {
			.Invalid_Token_Type,
			token.pos,
			token.value,
		}
	}

	p.pos += 1

	return node, {}
}

parser_peek :: proc(p: ^Parser, offset: int = 0) -> Token{
	if p.pos+offset > len(p.tokens) - 1 do return {}
	else do return p.tokens[p.pos+offset]
}

// ======================
//        CODEGEN
// ======================


