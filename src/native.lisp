;;;; native.lisp
;;;; The native code of the instructions of the VLM, encoded with holes by the
;;;; EigenLisp Metamachine, and the translation of bytecode into native code
;;;; by copying and filling them (design-specification, VLM draft 0, 5.4).
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(in-package #:eigl-vlm)

(defparameter +ending-instructions+ '("halt" "jump" "return" "return-single")
  "The instructions after which control never continues with the next one.")

(defvar *native-templates* '()
  "An alist from operating systems to the native templates of the VLM on them.")

(defun native-templates (&optional (os :linux))
  "The native code of each instruction of the VLM under the operating system OS,
as EIGL-METAMACHINE:NATIVE-TEMPLATES gives it, in a vector indexed by opcode."
  (or (cdr (assoc os *native-templates*))
      (let ((vector (make-array 256 :initial-element nil)))
        (dolist (template (eigl-metamachine:native-templates
                           (vlm-machine :os os) (host-target os)
                           (eigl-metamachine:read-instruction-set
                            (asdf:system-relative-pathname "eigl-metamachine" "targets/x86-64.description"))))
          (setf (aref vector (getf template :opcode)) template))
        (push (cons os vector) *native-templates*)
        vector)))

(defun %reachable-instructions (machine octets)
  "The instructions of the bytecode OCTETS that control can reach from its
start, in order of position: a list of (position name operands), where
OPERANDS is an alist from the names of the operands, lowercase strings, to
their values."
  (let ((seen (make-hash-table)) (work (list 0)) (found '()))
    (loop while work
          do (let ((position (pop work)))
               (unless (or (gethash position seen) (>= position (length octets)))
                 (setf (gethash position seen) t)
                 (multiple-value-bind (decoded length)
                     (eigl-metamachine:decode-instruction machine octets position)
                   (let* ((instruction (eigl-metamachine:find-instruction machine (first decoded)))
                          (name (string-downcase (symbol-name (first decoded))))
                          (operands (mapcar (lambda (syntax value)
                                              (cons (string-downcase (symbol-name syntax)) value))
                                            (eigl-metamachine:instruction-syntax instruction)
                                            (rest decoded)))
                          (offset (cdr (assoc "offset" operands :test #'string=))))
                     (push (list position name operands) found)
                     (when offset (push (+ position length offset) work))
                     (unless (member name +ending-instructions+ :test #'string=)
                       (push (+ position length) work)))))))
    (sort found #'< :key #'first)))

(defun %store-word (octets position value bits)
  "Store VALUE in BITS bits, least significant octet first, at POSITION."
  (dotimes (index (/ bits 8))
    (setf (aref octets (+ position index)) (ldb (byte 8 (* 8 index)) value))))

(defun translate-to-native (octets &key (os :linux))
  "Translate the bytecode OCTETS into native code for the operating system OS by
copying the native code of each instruction that control can reach and filling
its holes. Return the native code, a vector of octets, and its relocations, a
list of four integers for each, as INSTALL-CODE takes them."
  (let* ((machine (vlm-machine :os os))
         (templates (native-templates os))
         (instructions (%reachable-instructions machine octets))
         (starts (make-hash-table))
         (size 0))
    (dolist (instruction instructions)
      (setf (gethash (first instruction) starts) size)
      (incf size (length (getf (aref templates (aref octets (first instruction))) :octets))))
    (let ((native (make-array size :element-type '(unsigned-byte 8)))
          (relocations '()))
      (dolist (instruction instructions)
        (destructuring-bind (position name operands) instruction
          (declare (ignore name))
          (let* ((template (aref templates (aref octets position)))
                 (start (gethash position starts)))
            (replace native (getf template :octets) :start1 start)
            (loop for (hole field) in (getf template :holes)
                  do (%store-word native (+ start field)
                                  (if (eq hole :position) position (cdr (assoc hole operands :test #'string=)))
                                  64))
            (loop for (field end) in (getf template :jumps)
                  do (let* ((target (+ position (getf template :length) (cdr (assoc "offset" operands :test #'string=))))
                            (native-target (or (gethash target starts)
                                               (error "The jump at ~D reaches ~D, which is not an instruction." position target))))
                       (%store-word native (+ start field) (- native-target (+ start end)) 32)))
            (loop for (kind field index end) in (getf template :relocations)
                  do (push (list kind (+ start field) index (+ start end)) relocations)))))
      (values native (nreverse relocations)))))

(defun write-native-selector (pathname &key (os :linux))
  "Write to PATHNAME the native selector of the VLM on x86-64 under the
operating system OS: the patterns of the machine operations of Core's native
back end, the encoders of the instructions that they use, and the functions that
fill and encode them (EIGL-METAMACHINE:WRITE-NATIVE-SELECTOR; design-specification,
native back end draft 0, section 3.1). Core's build loads it in its boot."
  (eigl-metamachine:write-native-selector
   pathname (host-target os) (vlm-machine :os os)
   (eigl-metamachine:read-instruction-set
    (asdf:system-relative-pathname "eigl-metamachine" "targets/x86-64.description")))
  pathname)

(defun write-lowered-actions (pathname &key (os :linux))
  "Write to PATHNAME the lowering of the action of each instruction of the VLM
under the operating system OS into the machine operations of Core's native back
end, or the reason it is not lowered (EIGL-METAMACHINE:WRITE-LOWERED-ACTIONS;
design-specification, native back end draft 0, section 3.2). Core's build loads
it in its boot, beside the selector."
  (eigl-metamachine:write-lowered-actions pathname (vlm-machine :os os))
  pathname)

(defun write-native-table (pathname &key (os :linux))
  "Write to PATHNAME a form that sets *%NATIVE-TEMPLATES*, in the package of
EigenLisp Core, to the native code of the instructions of the VLM under the
operating system OS: for each instruction, its opcode, the length of its
bytecode, the names of its operands in the order of the encoding, its native
code, its holes, its jumps and its relocations (see NATIVE-TEMPLATES). Core
reads it to translate bytecode into native code."
  (let ((machine (vlm-machine :os os)))
    (with-open-file (stream pathname :direction :output :if-exists :supersede
                                     :external-format :utf-8)
      (format stream ";;;; Generated from the description of the VLM. Do not edit.~%")
      (format stream "(setq *%native-templates* '(~%")
      (loop for template across (native-templates os)
            when template
              do (let ((instruction (find (getf template :opcode) (eigl-metamachine:machine-instructions machine)
                                          :key #'eigl-metamachine:instruction-opcode)))
                   (format stream " (~D ~D (~{~S~^ ~}) #(~{~D~^ ~}) (~{(~S ~D)~^ ~}) (~{(~D ~D)~^ ~}) (~{(~D ~D ~D ~D)~^ ~}))~%"
                           (getf template :opcode) (getf template :length)
                           (loop for (field nil constant) in (eigl-metamachine:instruction-image instruction)
                                 unless constant collect (string-downcase (symbol-name field)))
                           (coerce (getf template :octets) 'list)
                           (loop for (hole position) in (getf template :holes)
                                 append (list (if (eq hole :position) "%position" hole) position))
                           (apply #'append (getf template :jumps))
                           (apply #'append (getf template :relocations)))))
      (format stream "))~%")))
  pathname)
