package main

when ODIN_OS == .Windows {
	// Matches shiver-language/llvm-bind on Windows
	foreign import llvm_sys "llvm-bind/llvm-install/lib/LLVM-C.lib"
} else {
	// Matches shiver-language/llvm-bind on Linux & macOS
	foreign import llvm_sys "system:LLVM"
}


when ODIN_ARCH == .amd64 {
	@(default_calling_convention = "c")
	foreign llvm_sys {
		LLVMInitializeX86TargetInfo :: proc() ---
		LLVMInitializeX86Target     :: proc() ---
		LLVMInitializeX86TargetMC   :: proc() ---
		LLVMInitializeX86AsmParser  :: proc() ---
		LLVMInitializeX86AsmPrinter :: proc() ---
	}

	init_native_target :: proc() {
		LLVMInitializeX86TargetInfo()
		LLVMInitializeX86Target()
		LLVMInitializeX86TargetMC()
		LLVMInitializeX86AsmParser()
		LLVMInitializeX86AsmPrinter()
	}
} else when ODIN_ARCH == .arm64 {
	@(default_calling_convention = "c")
	foreign llvm_sys {
		LLVMInitializeAArch64TargetInfo :: proc() ---
		LLVMInitializeAArch64Target     :: proc() ---
		LLVMInitializeAArch64TargetMC   :: proc() ---
		LLVMInitializeAArch64AsmParser  :: proc() ---
		LLVMInitializeAArch64AsmPrinter :: proc() ---
	}

	init_native_target :: proc() {
		LLVMInitializeAArch64TargetInfo()
		LLVMInitializeAArch64Target()
		LLVMInitializeAArch64TargetMC()
		LLVMInitializeAArch64AsmParser()
		LLVMInitializeAArch64AsmPrinter()
	}
}
