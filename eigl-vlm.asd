;;;; eigl-vlm.asd
;;;; System definitions of the EigenLisp VLM.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(defsystem "eigl-vlm"
  :description "The EigenLisp Virtual Lisp Machine: its description, and the
generation of its kernel by the EigenLisp Metamachine."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@protonmail.com>"
  :license "MIT"
  :version "0.11.0"
  :depends-on ("eigl-metamachine")
  :serial t
  :components ((:module "src"
                :serial t
                :components ((:file "package")
                             (:file "build")
                             (:file "native")
                             (:file "seed"))))
  :in-order-to ((test-op (test-op "eigl-vlm/test"))))

(defsystem "eigl-vlm/test"
  :description "Tests of the EigenLisp VLM."
  :author "Claude (Anthropic)"
  :license "MIT"
  :depends-on ("eigl-vlm")
  :serial t
  :components ((:module "test"
                :serial t
                :components ((:file "harness")
                             (:file "tests"))))
  :perform (test-op (operation component)
             (unless (uiop:symbol-call '#:eigl-vlm-test '#:run-tests)
               (error "Tests of eigl-vlm failed."))))
