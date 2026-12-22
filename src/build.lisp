;;;; build.lisp
;;;; Building the kernel of the VLM, and running programs on it.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(in-package #:eigl-vlm)

(defun vlm-machine ()
  "Return the expanded machine of the VLM description."
  (eigl-metamachine:expand-machine
   (eigl-metamachine:read-description
    (asdf:system-relative-pathname "eigl-vlm" "descriptions/vlm.description"))))

(defun host-target ()
  "Return the expanded target of the host: x86-64 Linux, the only target of
the proof of concept."
  (eigl-metamachine:expand-target
   (eigl-metamachine:read-description
    (asdf:system-relative-pathname "eigl-metamachine" "targets/x86-64-linux.description"))))

(defun build-vlm (directory &key (name "eigl-vlm"))
  "Build the kernel of the VLM for the host into DIRECTORY and return the
pathname of the executable."
  (eigl-metamachine:build-kernel (vlm-machine) (host-target) directory :name name))

(defun assemble-program (program &optional (machine (vlm-machine)))
  "Assemble PROGRAM, a list of instructions and labels of the VLM, into octets."
  (eigl-metamachine:assemble machine program))

(defun run-program (kernel octets)
  "Run the program OCTETS on the KERNEL executable, which reads it from its
standard input. Return its standard output, its standard error and its exit
status."
  (uiop:with-temporary-file (:stream stream :pathname pathname
                             :element-type '(unsigned-byte 8))
    (write-sequence octets stream)
    (finish-output stream)
    (uiop:run-program (list (namestring kernel))
                      :input pathname :output :string :error-output :string
                      :ignore-error-status t)))
