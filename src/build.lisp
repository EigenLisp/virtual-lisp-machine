;;;; build.lisp
;;;; Building the kernel of the VLM, and running programs on it.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(in-package #:eigl-vlm)

(defun %seed-data-form (seed)
  "Return the data form SEED of the description: the length of SEED in eight
octets, least significant first, followed by its octets, as a string whose
characters are the octets."
  (let* ((octets (or seed #()))
         (length (length octets))
         (string (make-string (+ 8 length))))
    (dotimes (index 8)
      (setf (char string index) (code-char (ldb (byte 8 (* 8 index)) length))))
    (dotimes (index length)
      (setf (char string (+ 8 index)) (code-char (aref octets index))))
    (list (intern "DATA" (quote #:eigl-description)) (intern "SEED" (quote #:eigl-description))
          :bytes string)))

(defun vlm-machine (&key seed)
  "Return the expanded machine of the VLM description, with SEED, a vector of
octets or NIL, built in as the data SEED."
  (let ((description (eigl-metamachine:read-description
                      (asdf:system-relative-pathname "eigl-vlm" "descriptions/vlm.description"))))
    (eigl-metamachine:expand-machine
     (eigl-metamachine:parse-description
      (append (list (list* (intern "DESCRIPTION" (quote #:eigl-description))
                           (eigl-metamachine:description-name description)
                           :kind :machine
                           :word-size (eigl-metamachine:description-word-size description)
                           (eigl-metamachine::description-options description)))
              (eigl-metamachine:description-forms description)
              (list (%seed-data-form seed)))))))

(defun host-target ()
  "Return the expanded target of the host: x86-64 Linux, the only target of
the proof of concept."
  (eigl-metamachine:expand-target
   (eigl-metamachine:read-description
    (asdf:system-relative-pathname "eigl-metamachine" "targets/x86-64-linux.description"))))

(defun build-vlm (directory &key (name "eigl-vlm") seed)
  "Build the kernel of the VLM for the host into DIRECTORY and return the
pathname of the executable. SEED, a vector of octets, is the program built
into the kernel; without it, the kernel reads its program from standard input."
  (eigl-metamachine:build-kernel (vlm-machine :seed seed) (host-target) directory :name name))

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
