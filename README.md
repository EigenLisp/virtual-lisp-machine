# EigenLisp VLM

This repository contains the source code of the EigenLisp VLM (Virtual Lisp Machine), the kernel of EigenLisp.

The VLM is defined by its description, [descriptions/vlm.description](descriptions/vlm.description), from which the [EigenLisp Metamachine](https://github.com/EigenLisp/metamachine) generates the kernel for a target architecture. The design and specification of EigenLisp are kept in [EigenLisp/design-specification](https://github.com/EigenLisp/design-specification); the VLM follows [draft 0 of its primitives](https://github.com/EigenLisp/design-specification/blob/main/specification/vlm-primitives-v0.md).

## Status

Version 0.1.0 is the proof of concept (see [Decisions](https://github.com/EigenLisp/design-specification/blob/main/plan/02-decisions.md), 2.8). Its kernel, generated for x86-64 Linux in GNU assembler syntax, provides:

1. tagged objects, allocation, and a copying garbage collector;
2. calls, tail calls, returns, closures, and the parsing of arguments;
3. multiple values;
4. special binding, catch and throw, and cleanups;
5. fixnum arithmetic, with traps on type errors and overflow;
6. objects with headers, raw access to their data, and code objects made at run time;
7. traps, handled by a Lisp function;
8. file input and output through system calls;
9. double floats;
10. literals of strings and octets, and calls with computed arguments.

## The Seed

The seed, [seed/seed.vasm](seed/seed.vasm), is a reader and an evaluator written in VLM assembly language. `build-seeded-vlm` assembles it and builds it into the kernel, which then reads forms from its standard input and evaluates them: EigenLisp Core is loaded by giving its source to the kernel. The seed's language has the special forms QUOTE, IF, PROGN, SETQ, LAMBDA and FUNCTION, macros, and primitives for the instructions of the VLM. A kernel built without a seed reads a program of VLM instructions from its standard input instead.

## Building and Testing

The system `eigl-vlm` requires the system `eigl-metamachine` and the GNU assembler and linker.

```lisp
(asdf:load-system "eigl-vlm")
(eigl-vlm:build-vlm "build/")          ; a kernel that runs a program from standard input
(eigl-vlm:build-seeded-vlm "build/")   ; a kernel with the seed built in
(asdf:test-system "eigl-vlm")
```

## About

The VLM was written by Claude (Anthropic), under the direction of the maintainer, "the Phoeron" Colin J.E. Lupton.

## License

The contents of this repository are distributed under the MIT License. See [LICENSE](LICENSE).
