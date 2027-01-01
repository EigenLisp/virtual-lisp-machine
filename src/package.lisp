;;;; package.lisp
;;;; The package of the EigenLisp VLM.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(defpackage #:eigl-vlm
  (:use #:common-lisp)
  (:export #:vlm-machine
           #:host-target
           #:build-vlm
           #:assemble-program
           #:run-program
           #:assemble-seed
           #:build-seeded-vlm
           #:write-instruction-table
           #:native-templates
           #:translate-to-native
           #:write-native-table
           #:write-native-selector
           #:write-lowered-actions)
  (:documentation "The EigenLisp VLM: expands the description of the Virtual Lisp
Machine, builds its kernel for the host with the EigenLisp Metamachine, and
assembles and runs programs on it."))
