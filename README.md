# EigenLisp VLM

This repository contains the source code of the EigenLisp VLM (Virtual Lisp Machine), the kernel of EigenLisp.

The VLM is defined by its description, [descriptions/vlm.description](descriptions/vlm.description), from which the [EigenLisp Metamachine](https://github.com/EigenLisp/metamachine) generates the kernel for a target architecture. The design and specification of EigenLisp are kept in [EigenLisp/design-specification](https://github.com/EigenLisp/design-specification); the VLM follows [draft 0 of its primitives](https://github.com/EigenLisp/design-specification/blob/main/specification/vlm-primitives-v0.md).

## Status

The proof of concept is complete (see [Decisions](https://github.com/EigenLisp/design-specification/blob/main/plan/02-decisions.md), 2.8), and the versions since are recorded in [CHANGELOG.md](CHANGELOG.md), one for each merged pull request. The kernel is generated for x86-64 Linux, in GNU assembler syntax, and for x86-64 Windows, with the MinGW-w64 binutils. It provides:

1. tagged objects, allocation, and a copying garbage collector, with forwarding objects and weak pointers, over a dynamic space that grows (see *Memory*);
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
12. the native code of each instruction, from which EigenLisp Core makes native code by copying and patching it (`write-native-table`, `translate-to-native`);
13. for Core's native back end, the selector and encoders of the machine operations on x86-64, and the lowering of each instruction's action into machine operations, which the Metamachine generates from the descriptions (`write-native-selector`, `write-lowered-actions`).

## The Seed

The seed, [seed/seed.vasm](seed/seed.vasm), is a reader and an evaluator written in VLM assembly language. `build-seeded-vlm` assembles it and builds it into the kernel, which then reads forms from its standard input and evaluates them: EigenLisp Core is loaded by giving its source to the kernel. The seed's language has the special forms QUOTE, IF, PROGN, SETQ, LAMBDA and FUNCTION, macros, and primitives for the instructions of the VLM. A kernel built without a seed reads a program of VLM instructions from its standard input instead.

## Memory

The dynamic space, the heap, is memory that the kernel obtains from the host as it runs, and grows as a program needs (VLM draft 0, 4.2). It starts at 64 MiB, or larger when an image needs it; when the objects that survive a collection fill more than half of it, the next collection copies into a space twice the size, and when a request does not fit even after a collection, the kernel collects again at once into a space large enough for it.

The runtime option `--dynamic-space-size` *size* sets a cap on the size of one semispace. *Size* is a decimal number of mebibytes, or a number followed by `MiB` or `GiB`, as in `--dynamic-space-size 4GiB`. Runtime options come before the name of the image, and the program does not see them among its arguments:

```
eigenlisp --dynamic-space-size 4GiB core.image
```

**The host's limit wins.** However large the cap, the kernel cannot obtain more memory than the host grants it: on Linux, the limits of `ulimit` (`setrlimit`), of cgroups and of the policy of overcommitment; on Windows, the commit limit and the limits of a job object. When the host refuses memory, the dynamic space grows no further, and a program that needs more exhausts the heap there, before the cap. Without the option, no cap applies other than the host's limit. During a collection, the old and the new space are both in use, so the dynamic space may occupy up to twice the cap.

The runtime option `--collect-every-allocation` makes every allocation collect the dynamic space first. It is for testing: it finds objects that the collector fails to keep or to update, such as those that compiled code holds where the collector does not look, at the cost of a run many times slower. Without it, allocation costs nothing more than before.

When the heap is exhausted, the kernel writes `EigenLisp VLM: unhandled trap 9` on its standard error and exits with status 70; an invalid runtime option is reported in the same way with the trap 18.

## Building and Testing

The system `eigl-vlm` requires the system `eigl-metamachine` and the GNU assembler and linker.

```lisp
(asdf:load-system "eigl-vlm")
(eigl-vlm:build-vlm "build/")          ; a kernel that runs a program from standard input
(eigl-vlm:build-seeded-vlm "build/")   ; a kernel with the seed built in
(eigl-vlm:build-seeded-vlm "build/" :os :windows)   ; the same for x86-64 Windows
(asdf:test-system "eigl-vlm")
```

The tests run programs of VLM instructions and of the seed on the kernel: arithmetic, calls, multiple values, closures, the collector and forwarding, the growth of the dynamic space and its cap, the dynamic environment, traps, output, doubles and their traps, literals and computed calls, the exhaustion of the stack, images, the system interface, code objects, and native code, its calls and its place in images. EigenLisp Core is tested on the kernel by its own tests.

## About

The VLM was written by Claude (Anthropic), under the direction of the maintainer, "the Phoeron" Colin J.E. Lupton.

## License

The contents of this repository are distributed under the MIT License. See [LICENSE](LICENSE).
