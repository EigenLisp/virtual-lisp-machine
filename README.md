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
8. file input and output through system calls.

The kernel reads the program to run from its standard input.

## Building and Testing

The system `eigl-vlm` requires the system `eigl-metamachine` and the GNU assembler and linker.

```lisp
(asdf:load-system "eigl-vlm")
(eigl-vlm:build-vlm "build/")      ; returns the pathname of the kernel
(asdf:test-system "eigl-vlm")
```

## About

The VLM was written by Claude (Anthropic), under the direction of the maintainer, "the Phoeron" Colin J.E. Lupton.

## License

The contents of this repository are distributed under the MIT License. See [LICENSE](LICENSE).
