;;;; seed.lisp
;;;; Assembly of the seed: functions written in VLM assembly language, with
;;;; symbolic locals, globals and literals, built into the program the kernel
;;;; runs first.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(in-package #:eigl-vlm)

;;; A seed source is a file of forms:
;;;
;;;   (globals name ...)                 names of globals, numbered from 1
;;;   (function name (:arguments (min max) :locals (name ...)) instruction ...)
;;;   (code name instruction ...)        a code object stored in global NAME
;;;   (primitive "NAME" count instruction ...)
;;;   (start instruction ...)            run after everything is installed
;;;
;;; Within instructions, (local-ref name), (local-set name), (global-ref name)
;;; and (global-set name) take symbolic operands, and (literal "text") pushes
;;; a new string. A FUNCTION begins by checking its arguments and allocating
;;; its locals; a PRIMITIVE checks that it receives COUNT arguments, runs its
;;; instructions and returns their single value. Primitives are installed as
;;; the functions of the symbols of their names; global 0 is reserved for the
;;; trap handler.

(defun %read-seed-forms (pathname)
  "Read the forms of the seed source at PATHNAME as data."
  (with-open-file (stream pathname :external-format :utf-8)
    (with-standard-io-syntax
      (let ((*read-eval* nil)
            (*package* (find-package '#:eigl-description)))
        (loop with end = (list :end)
              for form = (read stream nil end)
              until (eq form end)
              collect form)))))

(defun %name= (a b)
  "True when A and B are symbols of the same name."
  (and (symbolp a) (symbolp b) (string-equal (symbol-name a) (symbol-name b))))

(defvar *literal-counter* 0
  "The number of labels made for literals so far.")

(defun %fresh-label (prefix)
  "Return a new label of the seed's assembly language."
  (intern (format nil "~A-~D" prefix (incf *literal-counter*)) '#:eigl-description))

(defun %resolve (instruction locals globals)
  "Return the list of instructions that replaces INSTRUCTION, with its symbolic
operands resolved against LOCALS and GLOBALS, lists of names."
  (flet ((index-of (name names kind)
           (or (position name names :test #'%name=)
               (error "~A is not a ~A of the seed." name kind))))
    (if (or (symbolp instruction) (not (symbolp (first instruction))))
        (list instruction)
        (let ((head (symbol-name (first instruction))))
          (cond ((member head '("LOCAL-REF" "LOCAL-SET") :test #'string-equal)
                 (list (list (first instruction)
                             (index-of (second instruction) locals "local"))))
                ((member head '("GLOBAL-REF" "GLOBAL-SET") :test #'string-equal)
                 ;; A number is the index of a global itself, such as 0.
                 (list (list (first instruction)
                             (if (integerp (second instruction))
                                 (second instruction)
                                 (1+ (index-of (second instruction) globals "global"))))))
                ((string-equal head "LITERAL")
                 (let ((text (second instruction))
                       (data (%fresh-label "LITERAL"))
                       (after (%fresh-label "AFTER")))
                   (list (list (intern "LITERAL-STRING" '#:eigl-description) data (length text))
                         (list (intern "JUMP" '#:eigl-description) after)
                         data
                         (list :octets text)
                         after)))
                (t (list instruction)))))))

(defun %assemble-body (machine instructions locals globals)
  "Assemble INSTRUCTIONS with symbolic operands into octets."
  (eigl-metamachine:assemble
   machine
   (loop for instruction in instructions
         append (%resolve instruction locals globals))))

(defun %install (octets)
  "Return the instructions that push a code object holding OCTETS."
  (let ((data (%fresh-label "CODE"))
        (after (%fresh-label "AFTER")))
    (list (list (intern "LITERAL-OCTETS" '#:eigl-description) data (length octets))
          (list (intern "JUMP" '#:eigl-description) after)
          data
          (cons :octets (coerce octets 'list))
          after
          (list (intern "PUSH-NIL" '#:eigl-description))
          (list (intern "MAKE-CODE" '#:eigl-description)))))

(defun %sym (name)
  "Return the symbol NAME of the seed's assembly language."
  (intern name '#:eigl-description))

(defun assemble-seed (pathname &optional (machine (vlm-machine)))
  "Assemble the seed source at PATHNAME and return the octets of the program
that installs its functions, code objects and primitives, then runs its start."
  (let* ((*literal-counter* 0)
         (forms (%read-seed-forms pathname))
         (globals (loop for form in forms
                        when (%name= (first form) (%sym "GLOBALS"))
                          append (rest form)))
         (installs (quote ()))
         (primitives (quote ())))
    (flet ((add (instructions) (setf installs (append installs instructions)))
           (add-primitive (instructions) (setf primitives (append primitives instructions))))
      (dolist (form forms)
        (let ((kind (symbol-name (first form))))
          (cond
            ((string-equal kind "FUNCTION")
             (destructuring-bind (name (&key arguments locals) &rest body) (rest form)
               (let ((octets (%assemble-body
                              machine
                              (append
                               (list (list (%sym "CHECK-ARGUMENTS")
                                           (first arguments) (second arguments)))
                               (when locals
                                 (list (list (%sym "ALLOCATE-LOCALS") (length locals))))
                               body)
                              locals globals)))
                 (add (%install octets))
                 (add (list (list (%sym "MAKE-CLOSURE") 0)
                            (list (%sym "GLOBAL-SET")
                                  (1+ (position name globals :test #'%name=))))))))
            ((string-equal kind "CODE")
             (destructuring-bind (name &rest body) (rest form)
               (add (%install (%assemble-body machine body '() globals)))
               (add (list (list (%sym "GLOBAL-SET")
                                (1+ (position name globals :test #'%name=)))))))
            ((string-equal kind "PRIMITIVE")
             (destructuring-bind (name count &rest body) (rest form)
               (let ((octets (%assemble-body
                              machine
                              (append (list (list (%sym "CHECK-ARGUMENTS") count count))
                                      body
                                      (list (list (%sym "RETURN-SINGLE"))))
                              '() globals)))
                 ;; The symbol, slot 2, and the function: OBJECT-SET.
                 (add-primitive (%resolve (list (%sym "GLOBAL-REF") (%sym "INTERN")) '() globals))
                 (add-primitive (%resolve (list (%sym "LITERAL") name) (quote ()) globals))
                 (add-primitive (list (list (%sym "CALL") 1)
                                      (list (%sym "PUSH-FIXNUM") 2)))
                 (add-primitive (%install octets))
                 (add-primitive (list (list (%sym "MAKE-CLOSURE") 0)
                            (list (%sym "OBJECT-SET"))
                            (list (%sym "DROP")))))))
            ((string-equal kind "START")
             nil)
            ((string-equal kind "GLOBALS")
             nil)
            (t (error "~A is not a form of a seed source." kind)))))
      ;; Primitives are installed by interning, which needs the symbol table
      ;; that the start sets up: they are installed where the start says
      ;; (install-primitives).
      (let* ((start (find (%sym "START") forms :key (function first) :test (function %name=)))
             (start-instructions (loop for instruction in (rest start)
                                       append (%resolve instruction (quote ()) globals)))
             (marker (position-if (lambda (element)
                                    (and (consp element)
                                         (%name= (first element) (%sym "INSTALL-PRIMITIVES"))))
                                  start-instructions)))
        (unless marker
          (error "The start of the seed must contain (install-primitives)."))
        (eigl-metamachine:assemble
         machine
         (append installs
                 (subseq start-instructions 0 marker)
                 primitives
                 (subseq start-instructions (1+ marker))))))))

(defun build-seeded-vlm (directory &key (name "eigenlisp") (os :linux))
  "Build the kernel of the VLM for x86-64 under the operating system OS into
DIRECTORY with the seed built in, and return the pathname of the executable.
The kernel reads forms from its standard input and evaluates them."
  (let ((machine (vlm-machine :os os)))
    (build-vlm directory
               :name name
               :os os
               :seed (assemble-seed (asdf:system-relative-pathname "eigl-vlm" "seed/seed.vasm")
                                    machine))))
