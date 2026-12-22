;;;; discard-input.lisp
;;;; %DISCARD-INPUT drops the rest of the buffered input, so the form after it
;;;; is never read, and the seed ends with status 0.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(%discard-input)
(%halt 3)
