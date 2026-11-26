package main

import "core:fmt"

VERSION :: "-"

main :: proc(){
	bf_path, should_run := handle_args()
	if !should_run do return

	fmt.println(bf_path)
}
