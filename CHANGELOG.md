# Changelog

The versions of the EigenLisp VLM. The format follows [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and the versions follow [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html), by the rule of the [plan](https://github.com/EigenLisp/design-specification/blob/main/plan/02-decisions.md), decision 2.4, item 7: each merged pull request that changes the VLM gives it a new version. The versions up to 0.8.2 were assigned on 2026-12-29 by that rule, and may differ from those that `eigl-vlm.asd` stated at the time. Pull request #6, a comment only, gave no version.

## [0.15.0] - 2027-01-01

[#21](https://github.com/EigenLisp/virtual-lisp-machine/pull/21)

### Changed

- An instruction that can trap has exactly one result (design-specification, VLM draft 0, section 7.1), so that the value of a trap handler that returns takes its place. Three instructions did not, and a handler that returned from their traps left the stack wrong; on Core, `use-value` after `(truncate 1 0)` signaled that 1 was not a stream. They are changed incompatibly:
  - `fixnum-truncate`, which pushed the quotient and the remainder, is replaced by `fixnum-quotient` (opcode `#x63`) and `fixnum-remainder` (the new opcode `#x67`). The remainder of any dividend by -1 is 0, without computing it, since the host's division of the most negative fixnum by -1 overflows.
  - `double-bits`, which pushed the high and the low 32 bits, is replaced by `double-high-bits` (opcode `#x8a`) and `double-low-bits` (the new opcode `#x8e`).
  - `set-float-trap-mask` pushes its operand after setting the mask.
- The seed's primitives `%FIXNUM-QUOTIENT`, `%FIXNUM-REMAINDER`, `%DOUBLE-HIGH-BITS`, `%DOUBLE-LOW-BITS` and `%SET-FLOAT-TRAP-MASK` use them, with the same results as before.

### Fixed

- Twelve instructions, of eight rules, trapped on an operand that they had read with `peek` but not yet popped: the four of double arithmetic, `double-sqrt`, the three comparisons of doubles, `double-from-fixnum`, `double-truncate`, `heap-size` and `save-image`. A trap handler that returns a value, such as Core's restart `use-value`, then returned into the instruction with its operands still on the stack beneath the value, and the code after it read the wrong values. On Core, `(handler-bind ((type-error (lambda (c) (use-value 2d0 c)))) (list 10 20 (%double-add 'a 1d0) 30))` signaled that 10 was not a function. On the path that traps, each of these instructions now pops its operands first and traps with the one that it checked, as the other instructions do. The check still reads them without popping, so that they stay roots of the collector while the instruction allocates.

## [0.14.0] - 2027-01-01

[#20](https://github.com/EigenLisp/virtual-lisp-machine/pull/20)

### Added

- The save records of native code (design-specification, native back end draft 0, section 5):
  - The entries `native-allocate` and `native-trap`. Native code calls them with its operands on the object stack. Each pushes a save record and links it into a chain whose head is the new data item `native-save-chain`. `native-allocate` then allocates, possibly collecting, and replaces the size with the address of the memory. `native-trap` calls the trap handler through `native-call` and replaces the code and object with the handler's value. Each then restores the registers and returns.
  - The collector walks the chain of records. For each record it finds the map of the collector point in the map table of the function saved in the record, by binary search on the offset of the return address. It forwards the registers the map marks and the function. A record with no map table, or no entry for its offset, is fatal (code 20).
  - A non-local exit that restores the host stack pointer from `native-transfer` first drops the records below it.
- Tests that run hand-written native code: a value held in RSI across `native-allocate` survives a collection at every allocation when the map marks it, and the same code without a map table is fatal; `native-trap` returns the handler's value.

## [0.13.0] - 2027-01-01

[#19](https://github.com/EigenLisp/virtual-lisp-machine/pull/19)

### Changed

- A code object has a sixth boxed slot, the octet vector of its map table, or NIL (design-specification, native back end draft 0, section 5, item 4; plan decision 2.22, item 1, revised 2027-01-01). Its bytecode therefore begins 8 octets later. The map table is data, and stays in dynamic space; the code space holds only code.
- `install-code` pops a fourth operand, the map table, or NIL, above the relocations, and stores it in the sixth slot with the native code. This is incompatible: EigenLisp Core passes the new operand from common-lisp-core #38, and the two are merged together.

## [0.12.0] - 2026-12-31

[#18](https://github.com/EigenLisp/virtual-lisp-machine/pull/18)

### Added

- The runtime option `--collect-every-allocation`, which makes every allocation collect the dynamic space first, for testing the collector and the code that compiled programs run (design-specification, native back end draft 0, section 8, item 2). It costs nothing on the path of an allocation that fits: after each collection under it, the limit of the heap is set to the end of the allocation that the collection made room for, so that the next allocation fails its test of fit and collects.

### Changed

- The routine `is-dynamic-space-option` is replaced by `is-option`, which compares an argument with the name of any runtime option.

## [0.11.0] - 2026-12-31

[#17](https://github.com/EigenLisp/virtual-lisp-machine/pull/17)

### Changed

- The instruction `heap-size` pops a selector, 0 or 1, and pushes one value, the size of the current space or the cap, in place of pushing both, so that EigenLisp Core can call it as a primitive of one result. Programs that used it as of 0.10.0 must push the selector. A selector that is not a fixnum traps with code 1, and a fixnum other than 0 and 1 with the new trap code 19, an operand out of range; the problem was reported in a review of this pull request.

## [0.10.0] - 2026-12-31

[#16](https://github.com/EigenLisp/virtual-lisp-machine/pull/16)

### Added

- The runtime option `--dynamic-space-size`, which caps the size of one semispace of the dynamic space; the host's limit wins over it (design-specification, decision 2.27; VLM draft 0, 4.2). Runtime options precede the name of the image, and the instructions `process-argument-count` and `process-argument` no longer count them. An invalid option is fatal, with the trap 18.
- The instruction `heap-size` (#xBE), which pushes the size of the current space and the cap, or 0 when there is none.
- The routines `os-map-memory` and `os-unmap-memory` of both layers of the operating system: `mmap` and `munmap` on Linux, `VirtualAlloc` and `VirtualFree` on Windows.

### Changed

- The dynamic space is memory of the host, obtained at run time, in place of two semispaces of 64 MiB reserved in the data of the kernel. Each collection copies into a new space and returns the old one to the host; the space doubles when the objects that survive a collection fill more than half of it, and a request that does not fit after a collection is met by a collection into a space large enough for it. The heap is exhausted (trap 9) only when the host refuses memory, or at the cap. It starts at 64 MiB, or at the size that an image needs.
- An image larger than 64 MiB is loaded; it was refused.
- `heap-in-use` counts from the base of the current space, whatever its size.
- A program read from standard input is read into a buffer of 64 MiB from the host.

## [0.9.0] - 2026-12-30

[#15](https://github.com/EigenLisp/virtual-lisp-machine/pull/15)

### Added

- The instruction `poll-process` (#xBC), which gives the exit status of a process that has ended, as `wait-process` does, and otherwise -11 at once, without waiting: `wait4` with `WNOHANG` on Linux, `WaitForSingleObject` with a timeout of 0 on Windows.
- The instruction `kill-process` (#xBD), which sends a signal to a process: `kill` on Linux; on Windows, which has no signals, `TerminateProcess` with the exit code 128 plus the signal number, the status that Linux reports for a process ended by that signal.

## [0.8.2] - 2026-12-29

[#12](https://github.com/EigenLisp/virtual-lisp-machine/pull/12)

### Changed

- The routines of the call path are inline (`code-bytes`, `native-entry`, `enter-function`, `return-from-function`, `enter-native`, `return-from-native-frame` and `move-to-caller-frame`), so that calls and returns in the interpreter call no routines.

## [0.8.1] - 2026-12-29

[#11](https://github.com/EigenLisp/virtual-lisp-machine/pull/11)

### Changed

- Native code calls a callee that has native code directly, making its frame itself, and returns and makes tail calls inline (VLM draft 0, 5.4, items 2 and 6).

## [0.8.0] - 2026-12-29

[#10](https://github.com/EigenLisp/virtual-lisp-machine/pull/10)

### Added

- The native call path (VLM draft 0, 5.4): the entry `native-call`, frames with the native return marker, nested interpreters, and tail calls that stay proper between native code and bytecode.
- The native actions of the instructions of calls, returns and exit points, and catch and cleanup frames of 64 octets that record the continuation of either kind.
- The instructions `copy-octets` and `code-objects`.

### Changed

- Code objects have five boxed slots; their native code and its relocations are kept in images and installed again when an image is loaded.

## [0.7.0] - 2026-12-29

[#9](https://github.com/EigenLisp/virtual-lisp-machine/pull/9)

### Added

- The code space, outside the moving heap, and the instruction `install-code`, with relocations against the linkage table of the kernel.

### Changed

- Code objects have a third boxed slot, the address of their native code; their instructions begin at +32.

## [0.6.0] - 2026-12-28

[#8](https://github.com/EigenLisp/virtual-lisp-machine/pull/8)

### Added

- Floating-point exceptions: the operations on doubles trap with codes 15 to 18 for overflow, underflow, division by zero and an invalid operation, unless masked; the instructions `float-trap-mask` and `set-float-trap-mask`.

## [0.5.0] - 2026-12-28

[#7](https://github.com/EigenLisp/virtual-lisp-machine/pull/7)

### Added

- Weak pointers (widetag #xFF), which the collector and the image loader update.

## [0.4.0] - 2026-12-25

[#5](https://github.com/EigenLisp/virtual-lisp-machine/pull/5)

### Added

- Forwarding objects (widetag #xDF) and the instruction `forward-object`, which the accessors of objects and the collector follow.
- The instruction `time-zone`.

## [0.3.0] - 2026-12-23

[#4](https://github.com/EigenLisp/virtual-lisp-machine/pull/4)

### Added

- The instruction `symbol-function`, which reports an undefined function by its name.
- The instruction `entropy`.
- The widetags of complex numbers, simple bit vectors and array headers.

## [0.2.0] - 2026-12-23

[#3](https://github.com/EigenLisp/virtual-lisp-machine/pull/3)

### Added

- The system interface: instructions for files, directories, time, the environment, processes and sockets, over an operating-system layer for Linux and for Windows.
- The instructions `name-server` and `heap-in-use`.

## [0.1.0] - 2026-12-22

[#2](https://github.com/EigenLisp/virtual-lisp-machine/pull/2)

### Added

- The VLM of the proof-of-concept pass: its description, from which the Metamachine generates the kernel for x86-64 Linux.

[0.14.1]: https://github.com/EigenLisp/virtual-lisp-machine/pull/21
[0.14.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/20
[0.13.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/19
[0.12.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/18
[0.11.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/17
[0.10.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/16
[0.9.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/15
[0.8.2]: https://github.com/EigenLisp/virtual-lisp-machine/pull/12
[0.8.1]: https://github.com/EigenLisp/virtual-lisp-machine/pull/11
[0.8.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/10
[0.7.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/9
[0.6.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/8
[0.5.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/7
[0.4.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/5
[0.3.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/4
[0.2.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/3
[0.1.0]: https://github.com/EigenLisp/virtual-lisp-machine/pull/2
