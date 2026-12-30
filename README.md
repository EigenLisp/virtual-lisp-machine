# EigenLisp VLM

This repository contains the source code of the EigenLisp VLM (Virtual Lisp Machine), the kernel of EigenLisp.

The VLM is defined by its description, [descriptions/vlm.description](descriptions/vlm.description), from which the [EigenLisp Metamachine](https://github.com/EigenLisp/metamachine) generates the kernel for a target architecture. The design and specification of EigenLisp are kept in [EigenLisp/design-specification](https://github.com/EigenLisp/design-specification); the VLM follows [draft 0 of its primitives](https://github.com/EigenLisp/design-specification/blob/main/specification/vlm-primitives-v0.md).

## Status

The proof of concept is complete (see [Decisions](https://github.com/EigenLisp/design-specification/blob/main/plan/02-decisions.md), 2.8), and the versions since are recorded in [CHANGELOG.md](CHANGELOG.md), one for each merged pull request. The kernel is generated for x86-64 Linux, in GNU assembler syntax, and for x86-64 Windows, with the MinGW-w64 binutils. It provides:

1. tagged objects, allocation, and a copying garbage collector, with forwarding objects and weak pointers;
2. calls, tail calls, returns, closures, and the parsing of arguments;
3. multiple values;
4. special binding, catch and throw, and cleanups;
5. fixnum arithmetic, with traps on type errors and overflow;
6. double floats, with traps on the floating-point exceptions unless they are masked;
7. objects with headers, raw access to their data, and code objects made at run time;
8. traps, handled by a Lisp function;
9. a system interface for files, directories, time, the environment, processes and sockets, over an operating-system layer for Linux and for Windows;
10. images, which save the heap and are loaded at start-up;
11. native code: a code space outside the moving heap, the installation of native code made at run time, with relocations against the kernel's linkage table, and a call path on which native code and bytecode call each other, with proper tail calls between them (VLM draft 0, 5.4);
12. the native code of each instruction, from which EigenLisp Core makes native code by copying and patching it (`write-native-table`, `translate-to-native`).

## The Seed

The seed, [seed/seed.vasm](seed/seed.vasm), is a reader and an evaluator written in VLM assembly language. `build-seeded-vlm` assembles it and builds it into the kernel, which then reads forms from its standard input and evaluates them: EigenLisp Core is loaded by giving its source to the kernel. The seed's language has the special forms QUOTE, IF, PROGN, SETQ, LAMBDA and FUNCTION, macros, and primitives for the instructions of the VLM. A kernel built without a seed reads a program of VLM instructions from its standard input instead.

## Building and Testing

The system `eigl-vlm` requires the system `eigl-metamachine` and the GNU assembler and linker.

```lisp
(asdf:load-system "eigl-vlm")
(eigl-vlm:build-vlm "build/")          ; a kernel that runs a program from standard input
(eigl-vlm:build-seeded-vlm "build/")   ; a kernel with the seed built in
(eigl-vlm:build-seeded-vlm "build/" :os :windows)   ; the same for x86-64 Windows
(asdf:test-system "eigl-vlm")
```

The tests run programs of VLM instructions and of the seed on the kernel: arithmetic, calls, multiple values, closures, the collector and forwarding, the dynamic environment, traps, output, doubles and their traps, literals and computed calls, the exhaustion of the stack, images, the system interface, code objects, and native code, its calls and its place in images. EigenLisp Core is tested on the kernel by its own tests.

## About

The VLM was written by Claude (Anthropic), under the direction of the maintainer, "the Phoeron" Colin J.E. Lupton.

## License

The contents of this repository are distributed under the MIT License. See [LICENSE](LICENSE).
