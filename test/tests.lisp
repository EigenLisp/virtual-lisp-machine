;;;; tests.lisp
;;;; Tests of the EigenLisp VLM: programs assembled for the VLM and run on its
;;;; kernel, built for the host. When the environment variable EIGL_VLM_OS is
;;;; "windows", the kernel is built for Windows and run under Wine: the command
;;;; in the environment variable EIGL_WINE, or wine.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(in-package #:eigl-vlm-test)

(defvar *os*
  (if (string-equal (or (uiop:getenv "EIGL_VLM_OS") "") "windows") :windows :linux)
  "The operating system the kernels of the tests are built for.")

(defun windows-p () (eq *os* :windows))

(defun runner ()
  "The command that runs a kernel of the tests: Wine for Windows, or none."
  (if (windows-p) (list (or (uiop:getenv "EIGL_WINE") "wine")) '()))

(defun kernel-command (kernel &rest arguments)
  "The command that runs KERNEL with ARGUMENTS."
  (append (runner) (list (namestring kernel)) arguments))

(defun host-path (path)
  "PATH, a path of the host of the tests, as the kernel names it: under Wine,
on the drive Z:, which is the root of the file system."
  (if (windows-p) (concatenate 'string "Z:" (namestring path)) (namestring path)))

(defvar *kernel* nil
  "The kernel built for the tests.")

(defun kernel ()
  "Return the kernel, building it on first use."
  (or *kernel*
      (setf *kernel*
            (build-vlm (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory)) :os *os*))))

(defun run (program)
  "Assemble and run PROGRAM. Return its output, error output and exit status."
  (run-program (kernel) (assemble-program program) :runner (runner)))

(defun status (program)
  "Return the exit status of PROGRAM."
  (nth-value 2 (run program)))

(defun test-arithmetic ()
  "Fixnum arithmetic."
  (check "6 times 7 is 42"
         (= 42 (status '((push-fixnum 6) (push-fixnum 7) (fixnum-mul) (halt)))))
  (check "100 minus 58 is 42"
         (= 42 (status '((push-fixnum 100) (push-fixnum 58) (fixnum-sub) (halt)))))
  (check "the quotient of 47 by 10 is 4"
         (= 4 (status '((push-fixnum 47) (push-fixnum 10) (fixnum-quotient) (halt)))))
  (check "the remainder of 47 by 10 is 7"
         (= 7 (status '((push-fixnum 47) (push-fixnum 10) (fixnum-remainder) (halt)))))
  (check "the quotient of -47 by 10 is -4, and its remainder -7"
         (= 3 (status '((push-fixnum -47) (push-fixnum 10) (fixnum-quotient)
                        (push-fixnum -47) (push-fixnum 10) (fixnum-remainder)
                        (fixnum-sub) (halt)))))
  (check "the most negative fixnum has no remainder by -1"
         (= 0 (status '((push-fixnum -1) (push-fixnum 62) (fixnum-shift)
                        (push-fixnum -1) (fixnum-remainder) (halt)))))
  (check "a left shift by 3 of 5 is 40"
         (= 40 (status '((push-fixnum 5) (push-fixnum 3) (fixnum-shift) (halt)))))
  (check "a right shift by 2 of -8 is -2"
         (= 254 (status '((push-fixnum -8) (push-fixnum -2) (fixnum-shift) (halt))))))
(register-test 'test-arithmetic)

(defun test-calls ()
  "Calls, recursion and returns: the sum of 1 to 10."
  (check "the recursive sum of 1 to 10 is 55"
         (= 55 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil recursive)
                         (push-function) (push-fixnum 10) (call 1) (halt)
                         recursive
                         (check-arguments 1 1)
                         (argument-ref 0) (push-fixnum 0) (fixnum-eq) (jump-if-nil step)
                         (push-fixnum 0) (return-single)
                         step
                         (argument-ref 0)
                         (push-function) (argument-ref 0) (push-fixnum 1) (fixnum-sub) (call 1)
                         (fixnum-add) (return-single)))))
  (check "a tail-recursive loop of 100000 calls returns 3"
         (= 3 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil looping)
                        (push-function) (push-fixnum 100000) (call 1) (halt)
                        looping
                        (argument-ref 0) (push-fixnum 0) (fixnum-eq) (jump-if-nil again)
                        (push-fixnum 3) (return-single)
                        again
                        (push-function) (argument-ref 0) (push-fixnum 1) (fixnum-sub)
                        (tail-call 1))))))
(register-test 'test-calls)

(defun test-multiple-values ()
  "Values made from a list."
  (check "VALUES-LIST of (1 2) makes two values"
         (= 2 (status '((push-fixnum 1) (push-fixnum 2) (push-nil) (cons) (cons)
                        (values-list) (push-values) (halt)))))
  (check "VALUES-LIST of NIL makes no values, and pushes NIL"
         (= 0 (status '((push-nil) (values-list) (push-values) (halt))))))
(register-test 'test-multiple-values)

(defun test-closures ()
  "A closure over a value adds it to its argument."
  (check "a closure over 40 applied to 2 is 42"
         (= 42 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil closure)
                         (push-function) (push-fixnum 0) (object-ref)
                         (push-fixnum 40) (make-closure 1)
                         (push-fixnum 2) (call 1) (halt)
                         closure
                         (closure-ref 0) (argument-ref 0) (fixnum-add) (return-single))))))
(register-test 'test-closures)

(defun test-collection ()
  "A list survives many collections and keeps its contents."
  (check "the sum of a list of 1 to 1000 after 6000000 conses is 500500 (20 modulo 256)"
         (= 20 (status '((allocate-locals 2)
                         (push-nil) (local-set 0)
                         (push-fixnum 1000) (local-set 1)
                         build
                         (local-ref 1) (local-ref 0) (cons) (local-set 0)
                         (local-ref 1) (push-fixnum 1) (fixnum-sub) (dup) (local-set 1)
                         (push-fixnum 0) (fixnum-eq) (jump-if-nil build)
                         (push-fixnum 6000000) (local-set 1)
                         churn
                         (push-nil) (push-nil) (cons) (drop)
                         (local-ref 1) (push-fixnum 1) (fixnum-sub) (dup) (local-set 1)
                         (push-fixnum 0) (fixnum-eq) (jump-if-nil churn)
                         (collect) (drop)
                         (push-fixnum 0) (local-set 1)
                         sum
                         (local-ref 0) (jump-if-nil done)
                         (local-ref 1) (local-ref 0) (car) (fixnum-add) (local-set 1)
                         (local-ref 0) (cdr) (local-set 0)
                         (jump sum)
                         done
                         (local-ref 1) (halt))))))
(register-test 'test-collection)

(defun run-with-options (program options)
  "Assemble and run PROGRAM on the kernel with the runtime OPTIONS, a list of
strings. Return its output, error output and exit status."
  (uiop:with-temporary-file (:stream stream :pathname pathname :element-type '(unsigned-byte 8))
    (write-sequence (assemble-program program) stream)
    (finish-output stream)
    (uiop:run-program (apply #'kernel-command (kernel) options)
                      :input pathname :output :string :error-output :string
                      :ignore-error-status t)))

(defparameter +large-live-set+
  '((push-nil) (global-set 1)
    (push-fixnum 200) (global-set 2)
    more
    ;; An object of one mebibyte: a header and 131071 raw words.
    (push-fixnum 127) (push-fixnum 0) (push-fixnum 131071) (allocate-object)
    (global-ref 1) (cons) (global-set 1)
    (global-ref 2) (push-fixnum 1) (fixnum-sub) (dup) (global-set 2)
    (push-fixnum 0) (fixnum-eq) (jump-if-nil more)
    ;; The size of the current space, in units of 64 MiB.
    (push-fixnum 0) (heap-size) (push-fixnum -26) (fixnum-shift) (halt))
  "A program that keeps 200 MiB of objects alive, and exits with the size of
the dynamic space in units of 64 MiB.")

(defun test-dynamic-space ()
  "The dynamic space grows past its starting size up to the cap, and the
runtime options are hidden from the program (VLM draft 0, 4.2)."
  (check "200 MiB of live objects grow the dynamic space to 256 MiB or more"
         (<= 4 (status +large-live-set+)))
  (check "with a cap of 512 MiB, the space grows to 256 or 512 MiB"
         (member (nth-value 2 (run-with-options +large-live-set+ '("--dynamic-space-size" "512")))
                 '(4 8)))
  (check "with a cap of 128 MiB, the heap is exhausted (exit 70)"
         (= 70 (nth-value 2 (run-with-options +large-live-set+ '("--dynamic-space-size" "128MiB")))))
  (check "a cap in GiB is read"
         (= 1 (nth-value 2 (run-with-options '((process-argument-count) (halt))
                                             '("--dynamic-space-size" "1GiB")))))
  (check "an invalid size is fatal (exit 70)"
         (= 70 (nth-value 2 (run-with-options '((push-fixnum 0) (halt))
                                              '("--dynamic-space-size" "12KiB")))))
  (check "a selector of heap-size other than 0 and 1 traps with code 19 (fatal without a handler)"
         (search (format nil "unhandled trap 19~%") (nth-value 1 (run '((push-fixnum 2) (heap-size) (halt))))))
  (check "a selector of heap-size that is not a fixnum traps with code 1 (fatal without a handler)"
         (search (format nil "unhandled trap 1~%") (nth-value 1 (run '((push-nil) (heap-size) (halt))))))
  (check "the cap is reported, and the runtime options are not arguments of the program"
         (= 3 (nth-value 2 (run-with-options '((push-fixnum 1) (heap-size) (push-fixnum -26) (fixnum-shift)
                                               (process-argument-count) (fixnum-add) (halt))
                                             '("--dynamic-space-size" "128"))))))
(register-test 'test-dynamic-space)

(defparameter +garbage-conses+
  '((push-fixnum 1000) (global-set 2)
    more
    (push-fixnum 1) (push-fixnum 2) (cons) (drop)
    (global-ref 2) (push-fixnum 1) (fixnum-sub) (dup) (global-set 2)
    (push-fixnum 0) (fixnum-eq) (jump-if-nil more)
    ;; The octets of the heap in use, in units of 1 KiB, at most 255.
    (heap-in-use) (push-fixnum -10) (fixnum-shift) (halt))
  "A program that makes 1000 conses that nothing keeps, and exits with the
kibibytes of the heap in use.")

(defun test-collect-every-allocation ()
  "Under the runtime option --collect-every-allocation, every allocation
collects, so the conses that nothing keeps are not in the heap at the end; the
program's results are those of a run without it."
  (let ((normal (status +garbage-conses+))
        (collecting (nth-value 2 (run-with-options +garbage-conses+ '("--collect-every-allocation")))))
    (check "without the option, the 15 KiB or more of garbage stay in the heap"
           (<= (+ collecting 15) normal))
    (check "under the option, the program still runs to its end"
           (and (integerp collecting) (< collecting 70))))
  (check "the option combines with --dynamic-space-size, in either order"
         (= 3 (nth-value 2 (run-with-options '((push-fixnum 1) (heap-size) (push-fixnum -26) (fixnum-shift)
                                               (process-argument-count) (fixnum-add) (halt))
                                             '("--collect-every-allocation" "--dynamic-space-size" "128")))))
  (check "collecting at every allocation, the 200 MiB program fails only for the cap"
         (= 70 (nth-value 2 (run-with-options +large-live-set+
                                               '("--dynamic-space-size" "64" "--collect-every-allocation"))))))
(register-test 'test-collect-every-allocation)

(defun forwarding-program (&rest body)
  "A program that makes instance A, global 1, of two slots with 5 in its slot
0, and instance B, global 2, of three slots with 7 in its slot 0; makes A
forward to B; then runs BODY."
  (append '((push-fixnum 127) (push-fixnum 2) (push-fixnum 2) (allocate-object) (global-set 1)
            (global-ref 1) (push-fixnum 0) (push-fixnum 5) (object-set) (drop)
            (push-fixnum 127) (push-fixnum 3) (push-fixnum 3) (allocate-object) (global-set 2)
            (global-ref 2) (push-fixnum 0) (push-fixnum 7) (object-set) (drop)
            (global-ref 1) (global-ref 2) (forward-object) (drop))
          body))

(defun test-forwarding ()
  "Forwarding objects: an instance forwards to its replacement, and a
collection replaces references to it."
  (check "a slot of a forwarding instance is read from its replacement"
         (= 7 (status (forwarding-program '(global-ref 1) '(push-fixnum 0) '(object-ref) '(halt)))))
  (check "a slot of a forwarding instance is written to its replacement"
         (= 9 (status (forwarding-program '(global-ref 1) '(push-fixnum 2) '(push-fixnum 9) '(object-set) '(drop)
                                          '(global-ref 2) '(push-fixnum 2) '(object-ref) '(halt)))))
  (check "the widetag and size of a forwarding instance are those of its replacement"
         (= 121 (status (forwarding-program '(global-ref 1) '(widetag-of)
                                            '(global-ref 1) '(object-size) '(fixnum-add) '(fixnum-sub) '(halt)))))
  (check "after a collection, the forwarding instance is its replacement"
         (= 42 (status (forwarding-program '(collect) '(drop)
                                           '(global-ref 1) '(global-ref 2) '(eq) '(jump-if-nil wrong)
                                           '(global-ref 1) '(push-fixnum 0) '(object-ref) '(push-fixnum 35) '(fixnum-add)
                                           '(halt) 'wrong '(push-fixnum 1) '(halt)))))
  (check "forwarding a forwarding instance changes its replacement"
         (= 11 (status (forwarding-program '(push-fixnum 127) '(push-fixnum 1) '(push-fixnum 1) '(allocate-object)
                                           '(dup) '(push-fixnum 0) '(push-fixnum 11) '(object-set) '(drop)
                                           '(global-ref 1) '(swap) '(forward-object)
                                           '(push-fixnum 0) '(object-ref) '(halt))))))
(register-test 'test-forwarding)

(defun test-dynamic-environment ()
  "Special binding, catch and throw, and cleanups."
  (check "a bound symbol has its value, and NIL after unbinding"
         (= 5 (status '((push-fixnum 15) (push-fixnum 5) (push-fixnum 5) (allocate-object)
                        (dup) (global-set 1)
                        (push-fixnum 5) (bind)
                        (global-ref 1) (symbol-value)
                        (unbind 1)
                        (global-ref 1) (symbol-value) (jump-if-not-nil wrong)
                        (halt)
                        wrong (push-fixnum 1) (halt)))))
  (check "throw transfers its value to the catch"
         (= 99 (status '((push-fixnum 7) (catch-open handler)
                         (push-fixnum 7) (push-fixnum 99) (throw)
                         (push-fixnum 1) (halt)
                         handler (halt)))))
  (check "a throw runs the cleanup on its way"
         (= 47 (status '((push-fixnum 7) (catch-open handler)
                         (unwind-protect-open cleanup)
                         (push-fixnum 7) (push-fixnum 42) (throw)
                         (push-fixnum 1) (halt)
                         cleanup
                         (push-fixnum 5) (global-set 1)
                         (continue-unwind)
                         (push-fixnum 2) (halt)
                         handler
                         (global-ref 1) (fixnum-add) (halt)))))
  (check "a cleanup run by a throw may itself exit a cleanup frame normally"
         (= 47 (status '((push-fixnum 7) (catch-open handler)
                         (unwind-protect-open cleanup)
                         (push-fixnum 7) (push-fixnum 42) (throw)
                         (push-fixnum 1) (halt)
                         cleanup
                         (unwind-protect-open inner)
                         (unwind-protect-close)
                         inner
                         (push-fixnum 5) (global-set 1)
                         (continue-unwind)
                         (continue-unwind)
                         (push-fixnum 2) (halt)
                         handler
                         (global-ref 1) (fixnum-add) (halt)))))
  (check "a throw without a catch traps"
         (= 70 (status '((push-fixnum 7) (push-fixnum 1) (throw) (push-fixnum 0) (halt))))))
(register-test 'test-dynamic-environment)

(defun test-traps ()
  "Traps without a handler are fatal; with one, the handler's value replaces
the result of the instruction."
  (check "CAR of a fixnum without a handler exits with 70"
         (= 70 (status '((push-fixnum 1) (car) (halt)))))
  (check "a handler receives the trap code"
         (= 2 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                        (push-function) (global-set 0)
                        (push-fixnum 1) (car) (halt)
                        handler
                        (argument-ref 0) (return-single)))))
  (check "SYMBOL-FUNCTION of a symbol without a function traps with code 5 and the symbol"
         (= 5 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                        (push-function) (global-set 0)
                        (push-nil) (symbol-function) (halt)
                        handler
                        (argument-ref 1) (push-nil) (eq) (jump-if-nil wrong)
                        (argument-ref 0) (return-single)
                        wrong
                        (push-fixnum 99) (return-single))))))
(register-test 'test-traps)

(defun test-traps-after-pops ()
  "An instruction that traps pops its operands first, so that the value of a
handler that returns replaces its result and the stack below is as the
instruction leaves it: the value 99 pushed before the operands is added to the
code that the handler returns."
  (flet ((handled (operations)
           (status `((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                     (push-function) (global-set 0)
                     (push-fixnum 99) ,@operations (fixnum-add) (halt)
                     handler
                     (argument-ref 0) (return-single)))))
    (check "DOUBLE-FADD of a fixnum, the operand on top" (= 111 (handled '((push-fixnum 1) (push-fixnum 2) (double-fadd)))))
    (check "DOUBLE-FMUL of a fixnum, the operand below"
           (= 111 (handled '((push-fixnum 1) (push-fixnum 2) (double-from-fixnum) (double-fmul)))))
    (check "DOUBLE-SQRT of a fixnum" (= 111 (handled '((push-fixnum 1) (double-sqrt)))))
    (check "DOUBLE-FLT of a fixnum" (= 111 (handled '((push-fixnum 1) (push-fixnum 2) (double-flt)))))
    (check "DOUBLE-TRUNCATE of a fixnum" (= 111 (handled '((push-fixnum 1) (double-truncate)))))
    (check "DOUBLE-FROM-FIXNUM of a double"
           (= 100 (handled '((push-fixnum 1) (double-from-fixnum) (double-from-fixnum)))))
    (check "HEAP-SIZE of a selector out of range" (= 118 (handled '((push-fixnum 5) (heap-size)))))
    (check "FIXNUM-QUOTIENT by zero" (= 103 (handled '((push-fixnum 1) (push-fixnum 0) (fixnum-quotient)))))
    (check "FIXNUM-REMAINDER by zero" (= 103 (handled '((push-fixnum 1) (push-fixnum 0) (fixnum-remainder)))))
    (check "DOUBLE-HIGH-BITS of a fixnum" (= 111 (handled '((push-fixnum 1) (double-high-bits)))))
    (check "DOUBLE-LOW-BITS of a fixnum" (= 111 (handled '((push-fixnum 1) (double-low-bits)))))
    (check "SET-FLOAT-TRAP-MASK of NIL" (= 100 (handled '((push-nil) (set-float-trap-mask)))))))
(register-test 'test-traps-after-pops)

(defun test-output ()
  "Writing an octet vector to standard output."
  (check "the kernel writes hi"
         (string= (format nil "hi~%")
                  (run '((push-fixnum 63) (push-fixnum 1) (push-fixnum 2) (allocate-object)
                         (dup) (push-fixnum 0) (push-fixnum 3) (object-set) (drop)
                         (dup) (push-fixnum 0) (push-fixnum 104) (raw-set8) (drop)
                         (dup) (push-fixnum 1) (push-fixnum 105) (raw-set8) (drop)
                         (dup) (push-fixnum 2) (push-fixnum 10) (raw-set8) (drop)
                         (global-set 1)
                         (push-fixnum 1) (global-ref 1) (push-fixnum 0) (push-fixnum 3)
                         (write-octets) (drop)
                         (push-fixnum 0) (halt))))))
(register-test 'test-output)

(defun test-doubles ()
  "Double-float arithmetic, conversion and comparison."
  (check "1.5 plus 2.25 times 4 truncates to 15"
         ;; (1.5 + 2.25) * 4 = 15.0
         (= 15 (status '((push-fixnum 3) (double-from-fixnum) (push-fixnum 2) (double-from-fixnum)
                         (double-fdiv)
                         (push-fixnum 9) (double-from-fixnum) (push-fixnum 4) (double-from-fixnum)
                         (double-fdiv)
                         (double-fadd)
                         (push-fixnum 4) (double-from-fixnum) (double-fmul)
                         (double-truncate) (halt)))))
  (check "the square root of 1764 is 42"
         (= 42 (status '((push-fixnum 1764) (double-from-fixnum) (double-sqrt)
                         (double-truncate) (halt)))))
  (check "1.0 is less than 2.0"
         (= 1 (status '((push-fixnum 1) (double-from-fixnum) (push-fixnum 2) (double-from-fixnum)
                        (double-flt) (jump-if-nil wrong) (push-fixnum 1) (halt)
                        wrong (push-fixnum 0) (halt)))))
  (check "the high bits of 1.0 begin with #x3F"
         (= #x3F (status (quote ((push-fixnum 1) (double-from-fixnum) (double-high-bits) (push-fixnum -24) (fixnum-shift) (halt))))))
  (check "the low bits of a double float"
         (= 5 (status '((push-fixnum #x3FF00000) (push-fixnum 5) (double-from-bits)
                        (double-low-bits) (halt)))))
  (check "bits round-trip through a double float"
         (= #x3F (status '((push-fixnum #x3FF00000) (push-fixnum 0) (double-from-bits)
                           (double-high-bits) (push-fixnum -24) (fixnum-shift) (halt)))))
  (check "an operand that is not a double float traps"
         (= 70 (status '((push-fixnum 1) (push-fixnum 2) (double-fadd) (halt))))))
(register-test 'test-doubles)

(defun float-trap-code (instructions)
  "The exit status of a program that installs a trap handler, which exits
with the trap code, then runs INSTRUCTIONS, which leave the result of the
operation tested on the stack, and exits with 7 when no trap was taken."
  (status (append '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                    (push-function) (global-set 0))
                  instructions
                  '((drop) (push-fixnum 7) (halt)
                    handler
                    (argument-ref 0) (halt)))))

(defun test-float-traps ()
  "Floating-point exceptions trap with codes 15 to 18 unless masked (plan
decision 2.20); subnormal results and exact zeros do not trap."
  (flet ((double (high) `((push-fixnum ,high) (push-fixnum 0) (double-from-bits))))
    (check "a product that overflows traps with code 15"
           (= 15 (float-trap-code (append (double #x7FE00000) (double #x7FE00000) '((double-fmul))))))
    (check "a product that rounds to zero traps with code 16"
           (= 16 (float-trap-code (append (double #x00100000) (double #x00100000) '((double-fmul))))))
    (check "a quotient of one by zero traps with code 17"
           (= 17 (float-trap-code (append (double #x3FF00000) (double 0) '((double-fdiv))))))
    (check "a quotient of zero by zero traps with code 18"
           (= 18 (float-trap-code (append (double 0) (double 0) '((double-fdiv))))))
    (check "the square root of minus one traps with code 18"
           (= 18 (float-trap-code (append (double #x-40100000) '((double-sqrt))))))
    (check "a subnormal quotient does not trap"
           (= 7 (float-trap-code (append (double #x00100000) (double #x40000000) '((double-fdiv))))))
    (check "a difference of equal operands does not trap"
           (= 7 (float-trap-code (append (double #x00100000) (double #x00100000) '((double-fsub))))))
    (check "a masked overflow returns an infinity, and the mask reads back"
           (= 15 (status (append '((push-fixnum 15) (set-float-trap-mask) (drop))
                                 (double #x7FE00000) (double #x7FE00000)
                                 '((double-fmul) (drop) (float-trap-mask) (halt))))))))
(register-test 'test-float-traps)

(defun test-literals-and-dynamic-calls ()
  "Literal octets and strings, calls with a computed count, and APPLY-LIST."
  (check "a literal octet vector is written out"
         (string= (format nil "seed~%")
                  (run '((push-fixnum 1) (literal-octets text 5) (push-fixnum 0) (push-fixnum 5)
                         (write-octets) (drop) (push-fixnum 0) (halt)
                         text (:octets "seed" 10)))))
  (check "a literal string holds its characters"
         (= 101 (status '((literal-string text 4) (push-fixnum 1) (raw-ref32) (halt)
                          text (:octets "seed")))))
  (check "a call with a computed count passes its arguments"
         (= 9 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil callee)
                        (push-function) (push-fixnum 4) (push-fixnum 5) (push-fixnum 2)
                        (call-dynamic) (halt)
                        callee
                        (argument-ref 0) (argument-ref 1) (fixnum-add) (return-single)))))
  (check "APPLY-LIST spreads a list of arguments"
         (= 9 (status '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil callee)
                        (push-function)
                        (push-fixnum 4) (push-fixnum 5) (push-nil) (cons) (cons)
                        (apply-list) (halt)
                        callee
                        (argument-ref 0) (argument-ref 1) (fixnum-add) (return-single))))))
(register-test 'test-literals-and-dynamic-calls)

(defun test-built-in-seed ()
  "A kernel built with a seed runs it without reading standard input."
  (let* ((seed (assemble-program '((push-fixnum 33) (halt))))
         (kernel (build-vlm (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory))
                            :name "seeded" :seed seed :os *os*)))
    (check "the built-in seed runs"
           (= 33 (nth-value 2 (run-program kernel #() :runner (runner)))))))
(register-test 'test-built-in-seed)

(defun test-stack-exhaustion ()
  "Unbounded recursion exhausts the object stack and is fatal, not silent."
  (check "unbounded recursion exits with 70"
         (= 70 (status '((push-function) (call 0))))))
(register-test 'test-stack-exhaustion)

(defvar *seeded-kernel* nil
  "The kernel built with the seed, for the tests.")

(defun seeded-kernel ()
  "Return the kernel with the seed, building it on first use."
  (or *seeded-kernel*
      (setf *seeded-kernel*
            (build-seeded-vlm (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory)) :os *os*))))

(defun run-seed-file (name)
  "Run the seed test file NAME on the seeded kernel. Return its output, error
output and exit status."
  (uiop:run-program (kernel-command (seeded-kernel))
                    :input (resource (format nil "test/seed/~A" name))
                    :output :string :error-output :string :ignore-error-status t))

(defun test-seed ()
  "The seed reads and evaluates forms from standard input."
  (check "closures, recursion, macros, &rest and APPLY"
         (= 42 (nth-value 2 (run-seed-file "closures-and-macros.lisp"))))
  (multiple-value-bind (output error-output status) (run-seed-file "strings-and-output.lisp")
    (declare (ignore error-output))
    (check "a string is copied into octets and written out"
           (string= output (format nil "Hello, EigenLisp~%")))
    (check "#\\A reads as the character of code 65" (= 65 status)))
  (check "a byte-order mark and CR LF line ends are read past"
         (= 23 (nth-value 2 (run-seed-file "byte-order-mark.lisp"))))
  (check "recursion 200000 deep, and a collection"
         (= 2 (nth-value 2 (run-seed-file "deep-recursion.lisp"))))
  (check "an interpreted function called with too many arguments traps with code 6"
         (= 6 (nth-value 2 (run-seed-file "argument-counts.lisp"))))
  (check "%READ-OCTET reads the input after a form, and %UNREAD-OCTET puts an octet back"
         (= 65 (nth-value 2 (run-seed-file "read-octets.lisp"))))
  (check "%DISCARD-INPUT drops the buffered input"
         (= 0 (nth-value 2 (run-seed-file "discard-input.lisp")))))
(register-test 'test-seed)

(defun test-images ()
  "A program saves an image, and the kernel starts from it."
  (let* ((directory (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory)))
         (image (host-path (merge-pathnames "test.image" directory)))
         (program `((global-ref 1) (jump-if-not-nil restarted)
                    (push-fixnum 5) (global-set 1)
                    (push-function) (literal-octets path ,(+ (length image) 1)) (save-image)
                    (jump-if-nil failed)
                    (push-fixnum 0) (halt)
                    failed (push-fixnum 1) (halt)
                    restarted (global-ref 1) (push-fixnum 37) (fixnum-add) (halt)
                    path (:octets ,image 0))))
    (ensure-directories-exist directory)
    (check "a program saves an image" (= 0 (status program)))
    (check "the kernel starts from the image, with its globals"
           (= 42 (nth-value 2 (uiop:run-program (kernel-command (kernel) image)
                                                :ignore-error-status t))))
    (check "a kernel whose data lie elsewhere relocates the image"
           (= 42 (nth-value 2 (uiop:run-program (kernel-command (seeded-kernel) image)
                                                :ignore-error-status t))))
    (check "the kernel refuses a file that is not an image"
           (search "trap 16"
                   (nth-value 1 (uiop:run-program (kernel-command (kernel) (host-path (resource "test/tests.lisp")))
                                                  :error-output :string :ignore-error-status t))))
    (check "the kernel stops when it cannot open the image"
           (search "trap 15"
                   (nth-value 1 (uiop:run-program (kernel-command (kernel) (host-path "/nonexistent.image"))
                                                  :error-output :string :ignore-error-status t))))))
(register-test 'test-images)


(defun spawn-program (&optional (command "exit 5")
                                (then '((wait-process) (halt))))
  "A program that runs a shell with the command COMMAND, by default one that
exits with 5, and then the instructions THEN, with the identifier of the
process on the stack, by default to halt with the status of the shell: /bin/sh
-c COMMAND on Linux, cmd.exe /c COMMAND on Windows."
  (let ((shell (if (windows-p) "C:\\windows\\system32\\cmd.exe" "/bin/sh"))
        (option (if (windows-p) "/c" "-c")))
    `(;; The arguments: a simple vector of three paths.
      (push-fixnum 31) (push-fixnum 4) (push-fixnum 4) (allocate-object) (global-set 1)
      (global-ref 1) (push-fixnum 0) (push-fixnum 3) (object-set) (drop)
      (global-ref 1) (push-fixnum 1) (literal-octets sh ,(+ (length shell) 1)) (object-set) (drop)
      (global-ref 1) (push-fixnum 2) (literal-octets c 3) (object-set) (drop)
      (global-ref 1) (push-fixnum 3) (literal-octets exit ,(+ (length command) 1)) (object-set) (drop)
      (push-fixnum 31) (push-fixnum 1) (push-fixnum 1) (allocate-object) (global-set 2)
      (global-ref 2) (push-fixnum 0) (push-fixnum 0) (object-set) (drop)
      (literal-octets sh ,(+ (length shell) 1)) (global-ref 1) (global-ref 2)
      (push-fixnum -1) (push-fixnum -1) (push-fixnum -1) (spawn)
      ,@then
      sh (:octets ,shell 0) c (:octets ,option 0) exit (:octets ,command 0))))

(defun kill-program ()
  "A program that runs a shell that waits for five seconds, polls it, kills it
with the signal 9, and waits for it; it halts with the result of the poll plus
11, that of the kill, and the exit status, which are 0, 0 and 137 when the
poll finds the shell running and the signal ends it."
  (spawn-program (if (windows-p) "ping -n 6 127.0.0.1 > NUL" "sleep 5")
                 '((global-set 3)
                   (global-ref 3) (poll-process) (push-fixnum 11) (fixnum-add) (global-set 4)
                   (global-ref 3) (push-fixnum 9) (kill-process) (global-ref 4) (fixnum-add) (global-set 4)
                   (global-ref 3) (wait-process) (global-ref 4) (fixnum-add) (halt))))

(defun test-system-interface ()
  "The instructions of the system interface, through the layer of the operating
system of the tests."
  (let ((path (host-path (merge-pathnames "eigl-vlm-test/file.bin" (uiop:temporary-directory)))))
    (check "a file is written, its status read, and the file deleted"
           (= 3 (status `((literal-octets path ,(+ (length path) 1)) (dup) (global-set 1)
                          (push-fixnum 14) (open-file) (global-set 2)
                          (global-ref 2) (literal-octets text 3) (push-fixnum 0) (push-fixnum 3)
                          (write-octets) (drop)
                          (global-ref 2) (close-file) (drop)
                          (global-ref 1) (literal-octets status 24) (dup) (global-set 3) (file-status) (drop)
                          (global-ref 1) (delete-file) (drop)
                          (global-ref 3) (push-fixnum 8) (raw-ref8) (halt)
                          path (:octets ,path 0)
                          text (:octets "abc")
                          status (:octets ,(make-string 24 :initial-element #\x)))))))
  (check "the monotonic clock is positive"
         (= 1 (status '((push-fixnum 0) (push-fixnum 1) (clock) (fixnum-lt-s)
                        (jump-if-nil zero) (push-fixnum 1) (halt) zero (push-fixnum 0) (halt)))))
  (check "a kernel run without arguments has one argument, its own path"
         (= 1 (status '((process-argument-count) (halt)))))
  (check "the host is named by its number"
         (= (if (windows-p) 1 0) (status '((host-system) (halt)))))
  (check "a spawned shell exits with 5, and the parent waits for it"
         (= 5 (status (spawn-program))))
  (check "a running process is polled without waiting, killed by the signal 9, and exits with 137"
         (= 137 (status (kill-program))))
  (check "the name server of the host is read on Windows, and is absent on Linux"
         (let ((status (status '((push-fixnum 0) (literal-octets buffer 32) (name-server) (halt)
                                  buffer (:octets "                               " 0)))))
           ;; A dotted address has at most 15 octets; -38, ENOSYS, exits with 218.
           (if (windows-p) (< 6 status 16) (= status 218))))
  (check "the time zone is the structure of Windows, and fails on Linux"
         (= (if (windows-p) 172 218)
            (status `((literal-octets buffer 172) (time-zone) (halt)
                      buffer (:octets ,(make-string 172 :initial-element #\space))))))
  (check "32 octets of entropy are read from the system"
         (= 32 (status '((literal-octets buffer 32) (entropy) (halt)
                         buffer (:octets "                                ")))))
  (check "a pipe is made"
         (= 0 (status '((literal-octets pair 16) (make-pipe) (halt)
                        pair (:octets "xxxxxxxxxxxxxxxx")))))
  (check "an octet sent over a TCP connection to the kernel's own listener arrives"
         (= 65 (status '((literal-octets local 4) (push-fixnum 0) (push-fixnum 4) (socket-listen) (global-set 1)
                         (literal-octets local 4) (global-ref 1) (socket-local-port) (socket-connect) (global-set 2)
                         (global-ref 1) (socket-accept) (global-set 3)
                         (global-ref 2) (literal-octets a 1) (push-fixnum 0) (push-fixnum 1) (write-octets) (drop)
                         (global-ref 3) (literal-octets buffer 1) (dup) (global-set 4) (push-fixnum 0) (push-fixnum 1)
                         (read-octets) (drop)
                         (global-ref 4) (push-fixnum 0) (raw-ref8) (halt)
                         local (:octets 127 0 0 1) a (:octets "A") buffer (:octets "x"))))))
(register-test 'test-system-interface)

;;; Native code (plan decision 2.22)

(defun linkage-index (kind name)
  "The index of the entry of KIND, :ROUTINE or :DATA, named NAME in the linkage
table of the kernel of the tests."
  (position (list kind name) (eigl-metamachine:kernel-linkage (vlm-machine :os *os*)) :test #'equal))

(defun relocations (&rest relocations)
  "Instructions that push a simple vector of the RELOCATIONS, each a list of
four fixnums: a kind, the position of a field, an index of the linkage table
and the position of the end of the instruction."
  (let ((values (apply #'append relocations)))
    ;; A simple vector holds its length in its first slot, as in Core.
    (append `((push-fixnum 31) (push-fixnum ,(1+ (length values))) (push-fixnum ,(1+ (length values)))
              (allocate-object)
              (dup) (push-fixnum 0) (push-fixnum ,(length values)) (object-set) (drop))
            (loop for value in values
                  for index from 1
                  append `((dup) (push-fixnum ,index) (push-fixnum ,value) (object-set) (drop))))))

(defparameter +code-object+ '((literal-octets bytecode 1) (push-nil) (make-code))
  "Instructions that push a code object of one instruction, BYTECODE.")

(defun test-native-code ()
  "Native code installed in the code space is called, its relocations reach
the linkage table, and the ranges of code objects that do not survive a
collection are freed."
  (check "installed code that returns 42 is called"
         (= 42 (status `(,@+code-object+ (literal-octets native 11) (push-nil) (push-nil) (install-code)
                         (call-native) (halt)
                         bytecode (:octets 0)
                         native (:octets #x48 #xB8 84 0 0 0 0 0 0 0 #xC3)))))
  (check "a relocation of 64 bits holds the address of an item of data"
         (= 1 (status `(,@+code-object+ (literal-octets native 15)
                        ,@(relocations (list 0 2 (linkage-index :data "nil-object") 10))
                        (push-nil) (install-code) (call-native) (push-nil) (eq) (jump-if-nil bad)
                        (push-fixnum 1) (halt)
                        bad (push-fixnum 2) (halt)
                        bytecode (:octets 0)
                        ;; movabsq $0, %rax; addq $9, %rax; ret
                        native (:octets #x48 #xB8 0 0 0 0 0 0 0 0 #x48 #x83 #xC0 9 #xC3)))))
  (check "a relocation of 32 bits calls a routine of the kernel"
         (= (+ 21 (if (windows-p) 1 0))
            (status `(,@+code-object+ (literal-octets native 13)
                      ,@(relocations (list 1 1 (linkage-index :routine "os-host") 5))
                      (push-nil) (install-code) (dup) (jump-if-nil none) (call-native) (halt)
                      none (push-fixnum 99) (halt)
                      bytecode (:octets 0)
                      ;; call os_host; addq $21, %rax; shlq $1, %rax; ret
                      native (:octets #xE8 0 0 0 0 #x48 #x83 #xC0 21 #x48 #xD1 #xE0 #xC3)))))
  (check "the ranges of code objects that do not survive collections are reused"
         (= 1 (status `((push-fixnum 20000)
                        top (dup) (push-fixnum 0) (fixnum-eq) (jump-if-nil body) (push-fixnum 1) (halt)
                        body ,@+code-object+ (literal-octets native 11) (push-nil) (push-nil) (install-code)
                        (jump-if-nil fail) (collect) (drop) (push-fixnum 1) (fixnum-sub) (jump top)
                        fail (push-fixnum 2) (halt)
                        bytecode (:octets 0)
                        native (:octets #x48 #xB8 84 0 0 0 0 0 0 0 #xC3))))))
(register-test 'test-native-code)

(defun test-map-table-slot ()
  "A code object has six boxed slots, and INSTALL-CODE stores the map table in
the sixth, in dynamic space, where it survives collections as any object."
  (check "a new code object has six boxed slots, the sixth NIL"
         (= 1 (status `(,@+code-object+ (dup) (object-size) (drop) (push-fixnum 6) (fixnum-eq)
                        (jump-if-nil bad) (push-fixnum 5) (object-ref) (jump-if-nil good)
                        bad (push-fixnum 2) (halt)
                        good (push-fixnum 1) (halt)
                        bytecode (:octets 0)))))
  (check "the map table is stored in the sixth slot and survives a collection"
         (= 77 (status `(,@+code-object+ (literal-octets native 11) (push-nil)
                         (literal-octets maps 8) (install-code) (collect) (drop)
                         (push-fixnum 5) (object-ref) (push-fixnum 4) (raw-ref8) (halt)
                         bytecode (:octets 0)
                         native (:octets #x48 #xB8 84 0 0 0 0 0 0 0 #xC3)
                         maps (:octets 0 0 0 0 77 0 0 0))))))
(register-test 'test-map-table-slot)

(defparameter +allocating-native+
  '(;; movq 32(%r13), %rsi: its argument, a cons, is held in RSI.
    #x49 #x8B #x75 #x20
    ;; subq $8, %r12; movq $32, (%r12): 16 octets, a fixnum.
    #x49 #x83 #xEC #x08 #x49 #xC7 #x04 #x24 #x20 #x00 #x00 #x00
    ;; call native-allocate, whose return address is at offset 21.
    #xE8 #x00 #x00 #x00 #x00
    ;; addq $8, %r12: drops the memory.
    #x49 #x83 #xC4 #x08
    ;; The return of a native function of one argument, with its value in
  ;; RSI: movq 16(%r13), %r14; leaq 48(%r13), %r12; movq 24(%r13), %r13;
  ;; subq $8, %r12; movq %rsi, (%r12); ret
  #x4D #x8B #x75 #x10 #x4D #x8D #x65 #x30 #x4D #x8B #x6D #x18
  #x49 #x83 #xEC #x08 #x49 #x89 #x34 #x24 #xC3)
  "The native code of a function of one argument that holds its argument in
RSI across a call of the entry NATIVE-ALLOCATE, and returns it.")

(defparameter +trapping-native+
  '(;; subq $8, %r12; movq $14, (%r12): the code 7, a fixnum.
    #x49 #x83 #xEC #x08 #x49 #xC7 #x04 #x24 #x0E #x00 #x00 #x00
    ;; movq 32(%r13), %rcx; subq $8, %r12; movq %rcx, (%r12): its argument.
    #x49 #x8B #x4D #x20 #x49 #x83 #xEC #x08 #x49 #x89 #x0C #x24
    ;; call native-trap, whose return address is at offset 29.
    #xE8 #x00 #x00 #x00 #x00
    ;; movq (%r12), %rsi; addq $8, %r12: the handler's value.
    #x49 #x8B #x34 #x24 #x49 #x83 #xC4 #x08
    ;; The return of a native function of one argument, with its value in
  ;; RSI: movq 16(%r13), %r14; leaq 48(%r13), %r12; movq 24(%r13), %r13;
  ;; subq $8, %r12; movq %rsi, (%r12); ret
  #x4D #x8B #x75 #x10 #x4D #x8D #x65 #x30 #x4D #x8B #x6D #x18
  #x49 #x83 #xEC #x08 #x49 #x89 #x34 #x24 #xC3)
  "The native code of a function of one argument that traps with the code 7
and its argument, and returns the value of the trap handler.")

(defun native-with-map (length entry end map-length)
  "Instructions that push a function whose code has the LENGTH octets of
native code at the label NATIVE, which calls the kernel's ENTRY by a call whose
displacement ends at the offset END, and the map table of MAP-LENGTH octets at
the label MAPS, or none when MAP-LENGTH is NIL."
  `(,@+code-object+ (literal-octets native ,length)
    ,@(relocations (list 1 (- end 4) (linkage-index :entry entry) end))
    ,@(if map-length `((literal-octets maps ,map-length)) '((push-nil)))
    (install-code) (make-closure 0)))

(defun test-save-records ()
  "Native code that holds a tagged value in a register across a call of the
entry NATIVE-ALLOCATE finds it updated by the collector, as the map of the call
marks it; without a map table the collection is fatal; and NATIVE-TRAP calls
the trap handler and returns its value."
  (check "a register marked by the map is updated when every allocation collects"
         (= 42 (nth-value 2 (run-with-options
                             `(,@(native-with-map 46 "native-allocate" 21 8)
                               (push-fixnum 42) (push-nil) (cons) (call 1) (car) (halt)
                               bytecode (:octets 0)
                               native (:octets ,@+allocating-native+)
                               maps (:octets 21 0 0 0 1 0 0 0))
                             '("--collect-every-allocation")))))
  (check "a collection at a point of native code without a map table is fatal"
         (= 70 (nth-value 2 (run-with-options
                             `(,@(native-with-map 46 "native-allocate" 21 nil)
                               (push-fixnum 42) (push-nil) (cons) (call 1) (car) (halt)
                               bytecode (:octets 0)
                               native (:octets ,@+allocating-native+))
                             '("--collect-every-allocation")))))
  (check "a trap of native code calls the handler with its code and object"
         (= 42 (status `((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                         (push-function) (global-set 0)
                         ,@(native-with-map 58 "native-trap" 29 8)
                         (push-fixnum 35) (call 1) (halt)
                         handler
                         (argument-ref 0) (argument-ref 1) (fixnum-add) (return-single)
                         bytecode (:octets 0)
                         native (:octets ,@+trapping-native+)
                         maps (:octets 29 0 0 0 0 0 0 0))))))
(register-test 'test-save-records)

;;; The native call path (VLM draft 0, 5.4)

(defvar *data-labels* 0
  "The number of labels made for the data of native functions.")

(defun native-function (program)
  "Two values: instructions that push a function whose code holds the bytecode
of PROGRAM, a list of instructions and labels of the VLM, and its native code,
translated by TRANSLATE-TO-NATIVE and installed; and the data that those
instructions refer to, to be placed at the end of the program."
  (let* ((bytecode (assemble-program program (vlm-machine :os *os*)))
         (bytecode-label (intern (format nil "BYTECODE-~D" (incf *data-labels*))))
         (native-label (intern (format nil "NATIVE-~D" *data-labels*))))
    (multiple-value-bind (native relocations) (translate-to-native bytecode :os *os*)
      (values `((literal-octets ,bytecode-label ,(length bytecode)) (push-nil) (make-code)
                (literal-octets ,native-label ,(length native))
                ,@(if relocations (apply #'relocations relocations) '((push-nil)))
                (push-nil) (install-code) (make-closure 0))
              `(,bytecode-label (:octets ,@(coerce bytecode 'list))
                ,native-label (:octets ,@(coerce native 'list)))))))

(defun run-with-natives (main &rest functions)
  "The exit status of the program MAIN, run as bytecode, after it has stored in
global I + 1 the native function made of the Ith of FUNCTIONS, unless global 1
holds one already."
  (let ((setup '()) (data '()))
    (loop for function in functions
          for index from 1
          do (multiple-value-bind (instructions function-data) (native-function function)
               (setf setup (append setup instructions `((global-set ,index))))
               (setf data (append data function-data))))
    ;; Functions of MAIN run its code from its start: the setup runs once.
    (status (append '((global-ref 1) (jump-if-not-nil start)) setup '(start) main data))))

(defun test-native-calls ()
  "Native functions are called from bytecode and from native code, call
bytecode, recurse, make tail calls that do not grow the host stack, throw to
catch frames of either kind, and trap."
  (check "bytecode calls a native function, which returns 42"
         (= 42 (run-with-natives '((global-ref 1) (call 0) (halt))
                                 '((push-fixnum 42) (return-single)))))
  (check "a native function calls a bytecode function with an argument"
         (= 6 (run-with-natives '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil callee)
                                  (global-ref 1) (push-function) (call 1) (halt)
                                  callee (argument-ref 0) (push-fixnum 5) (fixnum-add) (return-single))
                                ;; Calls its argument with 1, and returns the result.
                                '((argument-ref 0) (push-fixnum 1) (call 1) (return-single)))))
  (check "a native function recurses natively: the sum of 1 to 100 is 5050"
         (= 186 (run-with-natives '((global-ref 1) (push-fixnum 100) (call 1)
                                    (push-fixnum 256) (fixnum-remainder) (halt))
                                  '((argument-ref 0) (push-fixnum 0) (fixnum-eq) (jump-if-nil step)
                                    (push-fixnum 0) (return-single)
                                    step
                                    (argument-ref 0)
                                    (push-function) (argument-ref 0) (push-fixnum 1) (fixnum-sub) (call 1)
                                    (fixnum-add) (return-single)))))
  (check "a native tail call of a million steps does not grow the host stack"
         (= 3 (run-with-natives '((global-ref 1) (push-fixnum 1000000) (call 1) (halt))
                                '((argument-ref 0) (push-fixnum 0) (fixnum-eq) (jump-if-nil step)
                                  (push-fixnum 3) (return-single)
                                  step
                                  (push-function) (argument-ref 0) (push-fixnum 1) (fixnum-sub) (tail-call 1)))))
  (check "tail calls alternating between native code and bytecode do not grow the host stack"
         (= 4 (run-with-natives '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil bytecode)
                                  (global-ref 1) (push-function) (push-fixnum 400000) (call 2) (halt)
                                  ;; The bytecode half: calls the native half with itself
                                  ;; and its count less one, in tail position.
                                  bytecode
                                  (global-ref 1) (push-function) (argument-ref 0) (push-fixnum 1) (fixnum-sub)
                                  (tail-call 2))
                                ;; The native half: returns 4 at 0, and otherwise calls
                                ;; its first argument with itself and the count, in
                                ;; tail position.
                                '((argument-ref 1) (push-fixnum 0) (fixnum-eq) (jump-if-nil step)
                                  (push-fixnum 4) (return-single)
                                  step
                                  (argument-ref 0) (argument-ref 1) (tail-call 1)))))
  (check "a throw in native code reaches a catch frame of bytecode"
         (= 9 (run-with-natives '((push-t) (catch-open caught) (global-ref 1) (call 0) (frame-close)
                                  (push-fixnum 1) (halt)
                                  caught (halt))
                                '((push-t) (push-fixnum 9) (throw) (push-fixnum 2) (return-single)))))
  (check "a throw in bytecode reaches a catch frame of native code"
         (= 11 (run-with-natives '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil thrower)
                                   (global-ref 1) (push-function) (call 1) (halt)
                                   thrower (push-t) (push-fixnum 10) (throw) (push-fixnum 2) (return-single))
                                 '((push-t) (catch-open caught) (argument-ref 0) (push-nil) (call 1) (frame-close)
                                   (push-fixnum 1) (return-single)
                                   caught (push-fixnum 1) (fixnum-add) (return-single)))))
  (check "a trap in native code calls the trap handler, and continues with its value"
         (= 12 (run-with-natives '((argument-count) (push-fixnum 0) (fixnum-eq) (jump-if-nil handler)
                                   (push-function) (global-set 0)
                                   (global-ref 1) (call 0) (halt)
                                   ;; The handler returns 11, the value of the trapping operation.
                                   handler (push-fixnum 11) (return-single))
                                 ;; NIL plus 1 traps; 1 is added to the value of the handler.
                                 '((push-nil) (push-fixnum 1) (fixnum-add) (push-fixnum 1) (fixnum-add)
                                   (return-single)))))
  (check "collections while native code runs keep its values"
         (= 50 (run-with-natives '((global-ref 1) (push-fixnum 50) (call 1) (halt))
                                 ;; Conses a list of its count, collecting each time, and
                                 ;; returns the length of the list.
                                 '((allocate-locals 2) (push-nil) (local-set 0) (argument-ref 0) (local-set 1)
                                   loop
                                   (local-ref 1) (push-fixnum 0) (fixnum-eq) (jump-if-not-nil done)
                                   (local-ref 1) (local-ref 0) (cons) (local-set 0)
                                   (collect) (drop)
                                   (local-ref 1) (push-fixnum 1) (fixnum-sub) (local-set 1)
                                   (jump loop)
                                   done
                                   (push-fixnum 0) (local-set 1)
                                   count
                                   (local-ref 0) (push-nil) (eq) (jump-if-not-nil end)
                                   (local-ref 1) (push-fixnum 1) (fixnum-add) (local-set 1)
                                   (local-ref 0) (cdr) (local-set 0)
                                   (jump count)
                                   end
                                   (local-ref 1) (return-single))))))
(register-test 'test-native-calls)

(defun test-native-code-in-images ()
  "An image keeps native code, which the kernel installs again when it starts
from the image, and COPY-OCTETS copies a range of octets."
  (let* ((directory (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory)))
         (image (host-path (merge-pathnames "native.image" directory))))
    (ensure-directories-exist directory)
    (multiple-value-bind (setup data) (native-function '((push-fixnum 33) (return-single)))
      (check "a program with a native function saves an image"
             (= 0 (status (append `((global-ref 1) (jump-if-not-nil restarted))
                                  setup
                                  `((global-set 1)
                                    (push-function) (literal-octets path ,(+ (length image) 1)) (save-image)
                                    (jump-if-nil failed)
                                    (push-fixnum 0) (halt)
                                    failed (push-fixnum 1) (halt)
                                    restarted (global-ref 1) (call 0) (halt))
                                  data
                                  `(path (:octets ,image 0)))))))
    (check "the native code of the image runs when the kernel starts from it"
           (= 33 (nth-value 2 (uiop:run-program (kernel-command (kernel) image)
                                                :ignore-error-status t)))))
  (check "COPY-OCTETS copies a range of octets"
         (= 100 (status '((literal-octets source 5) (push-fixnum 1)
                          (literal-octets destination 3) (push-fixnum 0) (push-fixnum 3) (copy-octets)
                          (push-fixnum 2) (raw-ref8) (halt)
                          source (:octets "abcde") destination (:octets "xyz"))))))
(register-test 'test-native-code-in-images)

(defun test-code-objects ()
  "CODE-OBJECTS finds the code objects without native code."
  (check "the code objects are found, and stored as elements of the vector"
         (= 79 (status '((push-fixnum 31) (push-fixnum 11) (push-fixnum 11) (allocate-object)
                         (dup) (push-fixnum 0) (push-fixnum 10) (object-set) (drop)
                         (dup) (code-objects) (drop)
                         ;; The widetag of the first element, a code object.
                         (push-fixnum 1) (object-ref) (widetag-of) (halt))))))
(register-test 'test-code-objects)

(defun test-native-lowering-files ()
  "The selector and the lowered actions that Core's build loads: each file is
the same when written twice; loaded into a package of its own, the selector has
patterns and the lowered actions cover every instruction, the arithmetic among
those lowered and the jumps among those that are not."
  (let* ((directory (merge-pathnames "eigl-vlm-test/" (uiop:temporary-directory)))
         (package (or (find-package "EIGL-VLM-LOWERING-TEST")
                      (make-package "EIGL-VLM-LOWERING-TEST" :use '("COMMON-LISP"))))
         (files '()))
    (ensure-directories-exist directory)
    (dolist (name '("selector" "lowered-actions"))
      (let ((first (merge-pathnames (format nil "~A.lisp" name) directory))
            (second (merge-pathnames (format nil "~A-again.lisp" name) directory)))
        (if (string= name "selector")
            (progn (write-native-selector first :os *os*) (write-native-selector second :os *os*))
            (progn (write-lowered-actions first :os *os*) (write-lowered-actions second :os *os*)))
        (check (format nil "the ~A file is the same when written twice" name)
               (string= (uiop:read-file-string first :external-format :utf-8)
                        (uiop:read-file-string second :external-format :utf-8)))
        (push first files)))
    (let ((*package* package))
      (dolist (file (reverse files)) (load file)))
    (let ((patterns (symbol-value (find-symbol "*NATIVE-PATTERN-TABLE*" package)))
          (actions (symbol-value (find-symbol "*NATIVE-LOWERED-ACTIONS*" package)))
          (machine (vlm-machine :os *os*)))
      (check "the selector has patterns" (plusp (hash-table-count patterns)))
      (check "every instruction has a lowering or a reason"
             (= (hash-table-count actions)
                (length (eigl-metamachine:machine-instructions machine))))
      (check "FIXNUM-ADD and FIXNUM-QUOTIENT are lowered"
             (every (lambda (name) (not (eq (first (gethash name actions)) :not-lowered)))
                    '(:fixnum-add :fixnum-quotient)))
      (check "JUMP is not lowered" (eq (first (gethash :jump actions)) :not-lowered)))))
(register-test 'test-native-lowering-files)
