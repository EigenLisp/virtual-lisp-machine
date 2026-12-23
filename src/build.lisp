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

(defun %description-key (pathname)
  "Return the key of the images of kernels built from the description at
PATHNAME: the 64-bit FNV-1a hash of its octets."
  (let ((hash 14695981039346656037))
    (with-open-file (stream pathname :element-type '(unsigned-byte 8))
      (loop for octet = (read-byte stream nil)
            while octet
            do (setf hash (ldb (byte 64 0) (* (logxor hash octet) 1099511628211)))))
    hash))

(defun %key-data-form (key)
  "Return the data form IMAGE-KEY of the description: KEY in eight octets, least
significant first, as a string whose characters are the octets."
  (let ((string (make-string 8)))
    (dotimes (index 8)
      (setf (char string index) (code-char (ldb (byte 8 (* 8 index)) key))))
    (list (intern "DATA" (quote #:eigl-description)) (intern "IMAGE-KEY" (quote #:eigl-description))
          :bytes string)))

(defun vlm-machine (&key seed (os :linux))
  "Return the expanded machine of the VLM description with the layer of the
operating system OS, :LINUX, with SEED, a vector of octets or NIL, built in as
the data SEED, and the key of its images."
  (let* ((pathname (asdf:system-relative-pathname "eigl-vlm" "descriptions/vlm.description"))
         (layer-pathname (asdf:system-relative-pathname
                          "eigl-vlm" (format nil "descriptions/os-~(~A~).description" os)))
         (description (eigl-metamachine:read-description pathname))
         (layer (eigl-metamachine:read-description layer-pathname)))
    (eigl-metamachine:expand-machine
     (eigl-metamachine:parse-description
      (append (list (list* (intern "DESCRIPTION" (quote #:eigl-description))
                           (eigl-metamachine:description-name description)
                           :kind :machine
                           :word-size (eigl-metamachine:description-word-size description)
                           (eigl-metamachine::description-options description)))
              (eigl-metamachine:description-forms description)
              (eigl-metamachine:description-forms layer)
              (list (%seed-data-form seed)
                    (%key-data-form (logxor (%description-key pathname)
                                            (%description-key layer-pathname)))))))))

(defun host-target (&optional (os :linux))
  "Return the expanded target of x86-64 under the operating system OS, :LINUX
or :WINDOWS."
  (eigl-metamachine:expand-target
   (eigl-metamachine:read-description
    (asdf:system-relative-pathname "eigl-metamachine"
                                   (format nil "targets/x86-64-~(~A~).description" os)))))

(defun build-vlm (directory &key (name "eigl-vlm") seed (os :linux))
  "Build the kernel of the VLM for x86-64 under the operating system OS,
:LINUX or :WINDOWS, into DIRECTORY and return the pathname of the executable.
SEED, a vector of octets, is the program built into the kernel; without it, the
kernel reads its program from standard input."
  (eigl-metamachine:build-kernel (vlm-machine :seed seed :os os) (host-target os) directory :name name))

(defun assemble-program (program &optional (machine (vlm-machine)))
  "Assemble PROGRAM, a list of instructions and labels of the VLM, into octets."
  (eigl-metamachine:assemble machine program))

(defun run-program (kernel octets &key runner)
  "Run the program OCTETS on the KERNEL executable, which reads it from its
standard input. RUNNER, a list of strings, is a command that runs the kernel,
such as Wine for a kernel for Windows. Return its standard output, its
standard error and its exit status."
  (uiop:with-temporary-file (:stream stream :pathname pathname
                             :element-type '(unsigned-byte 8))
    (write-sequence octets stream)
    (finish-output stream)
    (uiop:run-program (append runner (list (namestring kernel)))
                      :input pathname :output :string :error-output :string
                      :ignore-error-status t)))

(defun write-instruction-table (pathname &optional (machine (vlm-machine)))
  "Write to PATHNAME a form that sets the variable *VLM-INSTRUCTIONS* to the
table of the instructions of MACHINE: for each instruction, its name, its
opcode, and for each operand its width in bits and :SIGNED or :UNSIGNED, in
the order of the encoding. The form is read by the seed when Core is loaded,
so that Core's assembler encodes instructions as the kernel decodes them."
  (with-open-file (stream pathname :direction :output :if-exists :supersede
                                   :external-format :utf-8)
    (format stream ";;;; Generated from the description of the VLM. Do not edit.~%")
    (format stream "(setq *vlm-instructions* '(~%")
    (dolist (instruction (eigl-metamachine:machine-instructions machine))
      (format stream " (~A ~D~{ (~D ~(:~A~))~})~%"
              (eigl-metamachine:instruction-name instruction)
              (eigl-metamachine:instruction-opcode instruction)
              (loop for (field width constant) in (eigl-metamachine:instruction-image instruction)
                    unless constant
                      append (list width
                                   (if (eigl-metamachine::%signed-type-p
                                        machine
                                        (eigl-metamachine::%parameter-type instruction field))
                                       "signed" "unsigned")))))
    (format stream "))~%"))
  pathname)
