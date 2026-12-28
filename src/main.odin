/*
												  ====TODO==== 

	Ignore all non valid characters and dont allow for comments?	
						(brainfuck actually doesnt handle comments 
						and usually just ignores all non valid 
						characters, can create issues if you for 
						example want to comment out code)
	Support for different levels of optimization / update readme
	Optimize the compiler(compacting repeating commands and [+/-] for example)
*/

package main

import "core:strings"
import "core:strconv"
import "core:c"
import "core:fmt"
import "core:os"
import "core:mem"
import "core:time"
import "core:path/filepath"
import llvm "llvm-bind"

VERSION :: "-"
CELL_COUNT :: 30000

Error :: enum{
	None,

	// Lexer errors
	Invalid_Char,
	Nil_Token_Type,

	// Parser errors
	Invalid_Token_Type,
	No_Closing_Bracket,

	// Codegen errors
	Invalid_Node_Type,
	LLVM_Failed_Verify_Module,
	LLVM_Failed_Emit_Object,
	LLVM_Failed_Print_Module,
	LLVM_Failed_Target,
	LLVM_Failed_Passes,
	Invalid_Build_Mode,
	Linking_Error_Message,
	Linking_Error_Unknown,
	Output_Dir_Create_Failed,

	// File read errors
	Not_Valid_Bf_File,
	File_Read_Failed,
	Get_Abs_Path_Failed,
}

main :: proc(){
	start_time := time.now()

	defer free_all(context.temp_allocator)

	opt, should_run := handle_args()
	if !should_run do return

	bf_path_abs: string
	{
		err: os.Error
		bf_path_abs, err = os.get_absolute_path(opt.bf_path, context.temp_allocator)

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

	{
		codegen_opt := Codegen_Options{
			opt.out,
			opt.build_mode,
			opt.optimization
		}
		err: Codegen_Error
		if opt.build_mode == .Exe do err = build_binary(ast, codegen_opt)
		else do err, _ = compile_ast(ast, codegen_opt)
		if err.kind != .None{
			print_codegen_error(file_data, err)
			return
		}
	}

	if opt.time do fmt.println("Finished in", time.diff(start_time, time.now()))
}

// ==========================
//		       LEXER
// ==========================

Lexer_Error :: struct{
	kind: Error, 		// What type of error is it
	position: int, 	// Where in the code is the character causing the error
	char: rune, 		// Char that is causing the error 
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
//		  		PARSER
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
	pos: int,	 			// from Token.pos, useful for error messages
	body: []Node,  	// only used when kind == .Loop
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
//			  CODEGEN
// ======================

Codegen_Error :: struct{
	kind: Error,
	position: int,
	node_kind: Node_Kind,
	llvm_message: cstring,
	err_message: string,
}

Codegen :: struct {
	ctx:		llvm.ContextRef,
	mod:		llvm.ModuleRef,
	builder:	llvm.BuilderRef,
	main_fn:	llvm.ValueRef,
	ptr_addr:   llvm.ValueRef,

	// Cached types
	i8_ty:	  llvm.TypeRef,
	i32_ty:	 llvm.TypeRef,
	i64_ty:	 llvm.TypeRef,
	ptr_ty:	 llvm.TypeRef,

	// Cached external functions
	putchar_ty: llvm.TypeRef,
	putchar_fn: llvm.ValueRef,
	getchar_ty: llvm.TypeRef,
	getchar_fn: llvm.ValueRef,
}

Codegen_Options :: struct{
	output_path: string,
	mode: Build_Mode,
	optimization: Optimization_Level,
}

emit_nodes :: proc(cg: ^Codegen, nodes: []Node) -> Codegen_Error{
	for node in nodes{
		#partial switch node.kind{
		case .Ptr_Inc, .Ptr_Dec:
			offset: c.ulonglong = 1 if node.kind == .Ptr_Inc else ~c.ulonglong(0)
			cur_ptr  := llvm.BuildLoad2(cg.builder, cg.ptr_ty, cg.ptr_addr, "")
			indices  := [1]llvm.ValueRef{llvm.ConstInt(cg.i64_ty, offset, 1)}
			next_ptr := llvm.BuildGEP2(cg.builder, cg.i8_ty, cur_ptr, raw_data(&indices), 1, "")
			llvm.BuildStore(cg.builder, next_ptr, cg.ptr_addr)

		case .Data_Inc, .Data_Dec:
			delta: c.ulonglong = 1 if node.kind == .Data_Inc else ~c.ulonglong(0)
			cur_ptr := llvm.BuildLoad2(cg.builder, cg.ptr_ty, cg.ptr_addr, "")
			cur_val := llvm.BuildLoad2(cg.builder, cg.i8_ty, cur_ptr, "")
			new_val := llvm.BuildAdd(cg.builder, cur_val, llvm.ConstInt(cg.i8_ty, delta, 1), "")
			llvm.BuildStore(cg.builder, new_val, cur_ptr)

		case .Put_Char:
			cur_ptr := llvm.BuildLoad2(cg.builder, cg.ptr_ty, cg.ptr_addr, "")
			cur_val := llvm.BuildLoad2(cg.builder, cg.i8_ty, cur_ptr, "")
			ext_val := llvm.BuildZExt(cg.builder, cur_val, cg.i32_ty, "")
			args	:= [1]llvm.ValueRef{ext_val}
			llvm.BuildCall2(cg.builder, cg.putchar_ty, cg.putchar_fn, raw_data(&args), 1, "")

		case .Get_Char:
			in_val	:= llvm.BuildCall2(cg.builder, cg.getchar_ty, cg.getchar_fn, nil, 0, "")
			trunc_val := llvm.BuildTrunc(cg.builder, in_val, cg.i8_ty, "")
			cur_ptr   := llvm.BuildLoad2(cg.builder, cg.ptr_ty, cg.ptr_addr, "")
			llvm.BuildStore(cg.builder, trunc_val, cur_ptr)

		case .Loop:
			cond_bb := llvm.AppendBasicBlockInContext(cg.ctx, cg.main_fn, "loop_cond")
			body_bb := llvm.AppendBasicBlockInContext(cg.ctx, cg.main_fn, "loop_body")
			end_bb  := llvm.AppendBasicBlockInContext(cg.ctx, cg.main_fn, "loop_end")

			// Enter condition check
			llvm.BuildBr(cg.builder, cond_bb)

			// Emit loop condition
			llvm.PositionBuilderAtEnd(cg.builder, cond_bb)
			cur_ptr := llvm.BuildLoad2(cg.builder, cg.ptr_ty, cg.ptr_addr, "")
			cur_val := llvm.BuildLoad2(cg.builder, cg.i8_ty, cur_ptr, "")
			is_zero := llvm.BuildICmp(cg.builder, .EQ, cur_val, llvm.ConstInt(cg.i8_ty, 0, 0), "")
			llvm.BuildCondBr(cg.builder, is_zero, end_bb, body_bb)

			// Emit loop body recursively
			llvm.PositionBuilderAtEnd(cg.builder, body_bb)
			emit_nodes(cg, node.body)
			llvm.BuildBr(cg.builder, cond_bb)

			// Continue after loop
			llvm.PositionBuilderAtEnd(cg.builder, end_bb)

		case:
			return {
				.Invalid_Node_Type,
				node.pos,
				node.kind,
				"",
				"",
			}
		}
	}

	return {}
}

compile_ast :: proc(ast: Ast, codegen_opt: Codegen_Options) -> (Codegen_Error, string){
	init_native_target()
	ctx := llvm.ContextCreate()
	defer llvm.ContextDispose(ctx)

	mod := llvm.ModuleCreateWithNameInContext("bf_module", ctx)
	defer llvm.DisposeModule(mod)

	builder := llvm.CreateBuilderInContext(ctx)
	defer llvm.DisposeBuilder(builder)

	i8_ty := llvm.Int8TypeInContext(ctx)
	i32_ty := llvm.Int32TypeInContext(ctx)
	i64_ty := llvm.Int64TypeInContext(ctx)
	void_ty := llvm.VoidTypeInContext(ctx)
	ptr_ty := llvm.PointerTypeInContext(ctx, 0)

	// External C functions
	calloc_params := [2]llvm.TypeRef{i64_ty, i64_ty}
	calloc_ty := llvm.FunctionType(ptr_ty, raw_data(&calloc_params), 2, 0)
	calloc_fn := llvm.AddFunction(mod, "calloc", calloc_ty)

	noalias_kind := llvm.GetEnumAttributeKindForName("noalias", 7)
	noalias_attr := llvm.CreateEnumAttribute(ctx, noalias_kind, 0)
	llvm.AddAttributeAtIndex(calloc_fn, 0, noalias_attr)

	free_params := [1]llvm.TypeRef{ptr_ty}
	free_ty := llvm.FunctionType(void_ty, raw_data(&free_params), 1, 0)
	free_fn := llvm.AddFunction(mod, "free", free_ty)

	putchar_params := [1]llvm.TypeRef{i32_ty}
	putchar_ty := llvm.FunctionType(i32_ty, raw_data(&putchar_params), 1, 0)
	putchar_fn := llvm.AddFunction(mod, "putchar", putchar_ty)

	getchar_ty := llvm.FunctionType(i32_ty, nil, 0, 0)
	getchar_fn := llvm.AddFunction(mod, "getchar", getchar_ty)

	main_ty := llvm.FunctionType(i32_ty, nil, 0, 0)
	main_fn := llvm.AddFunction(mod, "main", main_ty)

	entry_bb := llvm.AppendBasicBlockInContext(ctx, main_fn, "entry")
	llvm.PositionBuilderAtEnd(builder, entry_bb)

	// Tape setup
  calloc_args := [2]llvm.ValueRef{llvm.ConstInt(i64_ty, CELL_COUNT, 0), llvm.ConstInt(i64_ty, 1, 0)}
  tape := llvm.BuildCall2(builder, calloc_ty, calloc_fn, raw_data(&calloc_args), 2, "tape")
  ptr_addr := llvm.BuildAlloca(builder, ptr_ty, "ptr_addr")
  llvm.BuildStore(builder, tape, ptr_addr)

	cg := Codegen{
		ctx        = ctx,
		mod        = mod,
		builder    = builder,
		main_fn    = main_fn,
		ptr_addr   = ptr_addr,
		i8_ty      = i8_ty,
		i32_ty     = i32_ty,
		i64_ty     = i64_ty,
		ptr_ty     = ptr_ty,
		putchar_ty = putchar_ty,
		putchar_fn = putchar_fn,
		getchar_ty = getchar_ty,
		getchar_fn = getchar_fn,
	}

	// Walk the AST
	{
		err := emit_nodes(&cg, ast)
		if err.kind != .None do return err, ""
	}
	

	// Cleanup
	free_args := [1]llvm.ValueRef{tape}
	llvm.BuildCall2(builder, free_ty, free_fn, raw_data(&free_args), 1, "")
	llvm.BuildRet(builder, llvm.ConstInt(i32_ty, 0, 0))

	{
		err: Codegen_Error
		if llvm.VerifyModule(mod, .ReturnStatusAction, &err.llvm_message) != 0{
			err.kind = .LLVM_Failed_Verify_Module
			return err, ""
		}
	}

	llvm_output_path: string

	{
		triple := llvm.GetDefaultTargetTriple()
		defer llvm.DisposeMessage(triple)

		llvm.SetTarget(mod, triple)

		target: llvm.TargetRef
		target_codegen_err: Codegen_Error
		if llvm.GetTargetFromTriple(triple, &target, &target_codegen_err.llvm_message) != 0 {
			target_codegen_err.kind = .LLVM_Failed_Target
			return target_codegen_err, ""
		}

		cpu := llvm.GetHostCPUName()
		defer llvm.DisposeMessage(cpu)
		features := llvm.GetHostCPUFeatures()
		defer llvm.DisposeMessage(features)

		target_machine := llvm.CreateTargetMachine(
			target,
			triple,
			cpu,
			features,
			.Aggressive,
			.Default,
			.Default,
		)
		defer llvm.DisposeTargetMachine(target_machine)

		data_layout := llvm.CreateTargetDataLayout(target_machine)
		defer llvm.DisposeTargetData(data_layout)
		llvm.SetModuleDataLayout(mod, data_layout)

		pass_opts := llvm.CreatePassBuilderOptions()
		defer llvm.DisposePassBuilderOptions(pass_opts)

		optimization := strings.clone_to_cstring(fmt.tprintf("default<%v>", codegen_opt.optimization), context.temp_allocator)

		pass_codegen_err: Codegen_Error
		if pass_err := llvm.RunPasses(mod, optimization, target_machine, pass_opts); pass_err != nil {
			pass_codegen_err.llvm_message = llvm.GetErrorMessage(pass_err)
			pass_codegen_err.kind = .LLVM_Failed_Passes
			return pass_codegen_err, ""
		}

		{
			// Ensure output directory exists
			{
				err := create_out_dir(codegen_opt.output_path)
				if err.kind != .None do return err, ""
			}

			err: Codegen_Error
			switch codegen_opt.mode{
			case .Exe:
				// Build object file when mode is .Exe
				// Exe has to handle the linking some other way, not through llvm
				err, llvm_output_path = build_obj(target_machine, mod, codegen_opt.output_path)
			case .Obj:
				err, llvm_output_path = build_obj(target_machine, mod, codegen_opt.output_path)
			case .Asm:
				err, llvm_output_path = build_asm(target_machine, mod, codegen_opt.output_path)
			case .LLVM_IR:
				err, llvm_output_path = build_llvm_ir(mod, codegen_opt.output_path)
			case:
				err.kind = .Invalid_Build_Mode
			}

			if err.kind != .None do return err, llvm_output_path
		}
	}

	return {}, llvm_output_path
}

link_executable :: proc(obj_path: string, bin_path: string) -> Codegen_Error{
	bin_path := bin_path
	cmd: []string

	when ODIN_OS == .Windows{
		if len(filepath.ext(bin_path)) == 0 {
			bin_path = strings.join({bin_path, "exe"}, ".")
		}
		cmd = {"clang", obj_path, "-o", bin_path}
	}else {
		cmd = {"cc", obj_path, "-o", bin_path}
	}

	state, _, stderr, err := os.process_exec({command = cmd}, context.temp_allocator)
	if err != nil || state.exit_code != 0 {
		if len(stderr) > 0 do return {
			.Linking_Error_Message,
			0,
			.Nil,
			"",
			string(stderr),
		}
		else do return {
			.Linking_Error_Unknown,
			0,
			.Nil,
			"",
			"",
		}
	}

	return {}
}

build_binary :: proc(ast: Ast, codegen_opt: Codegen_Options) -> Codegen_Error{
	codegen_opt := codegen_opt
	codegen_opt.mode = .Exe // build mode needs to be exe for binary generation

	err, obj_path := compile_ast(ast, codegen_opt)
	defer if obj_path != "" do os.remove(obj_path)
	if err.kind != .None do return err

	return link_executable(obj_path, codegen_opt.output_path)
}

build_obj :: proc(target_machine: llvm.TargetMachineRef, mod: llvm.ModuleRef, output_path: string) -> (Codegen_Error, string) {
	obj_file_suffix : string = ODIN_OS == .Windows ? "obj" : "o"
	obj_path := strings.join({output_path, obj_file_suffix}, ".")

	// Copy cstring into a mutable [^]u8 buffer (LLVM C API expects non-const char*)
	path_str := obj_path
	path_buf := make([]u8, len(path_str) + 1, context.temp_allocator)
	copy(path_buf, path_str)
	path_buf[len(path_str)] = 0

	err: Codegen_Error
	if llvm.TargetMachineEmitToFile(
		target_machine,
		mod,
		cstring(raw_data(path_buf)),
		.ObjectFile,
		&err.llvm_message,
	) != 0 {
		err.kind = .LLVM_Failed_Emit_Object
		return err, ""
	}

	return err, obj_path
}

build_asm :: proc(target_machine: llvm.TargetMachineRef, mod: llvm.ModuleRef, output_path: string) -> (Codegen_Error, string) {
	asm_file_suffix : string = "s"
	asm_path := strings.join({output_path, asm_file_suffix}, ".")

	// Copy cstring into a mutable [^]u8 buffer (LLVM C API expects non-const char*)
	path_str := asm_path
	path_buf := make([]u8, len(path_str) + 1, context.temp_allocator)
	copy(path_buf, path_str)
	path_buf[len(path_str)] = 0

	err: Codegen_Error
	if llvm.TargetMachineEmitToFile(
		target_machine,
		mod,
		cstring(raw_data(path_buf)),
		.AssemblyFile,
		&err.llvm_message,
	) != 0 {
		err.kind = .LLVM_Failed_Emit_Object
		return err, ""
	}

	return err, asm_path
}

build_llvm_ir :: proc(mod: llvm.ModuleRef, output_path: string) -> (Codegen_Error, string) {
	ir_file_suffix : string = "ll"
	ir_path := strings.join({output_path, ir_file_suffix}, ".")

	path_str := ir_path
	path_buf := make([]u8, len(path_str) + 1, context.temp_allocator)
	copy(path_buf, path_str)
	path_buf[len(path_str)] = 0

	err: Codegen_Error
	if llvm.PrintModuleToFile(
		mod,
		cstring(raw_data(path_buf)),
		&err.llvm_message,
	) != 0 {
		err.kind = .LLVM_Failed_Print_Module
		return err, ""
	}

	return err, ir_path

}
