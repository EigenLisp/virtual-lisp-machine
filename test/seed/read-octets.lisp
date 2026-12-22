;;;; read-octets.lisp
;;;; The octet after a form is read by %READ-OCTET; its code is the exit status.
;;;;
;;;; Copyright (c) 2026 The EigenLisp Contributors. MIT License.

(%unread-octet (%read-octet))
(%halt (%read-octet))A