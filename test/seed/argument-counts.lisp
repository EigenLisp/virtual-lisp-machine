;;;; argument-counts.lisp
;;;; Interpreted functions trap with code 6 when called with too many
;;;; arguments. A trap handler returns the trap code, which is the exit status.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(%set-trap-handler (lambda (code object) (%halt code)))
(%object-set 'two 2 (lambda (a b) b))
(two 1 2 3)
(%halt 0)
