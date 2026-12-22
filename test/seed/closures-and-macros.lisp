;;;; Closures, recursion, macros, &rest and APPLY in the seed.
; functions live in the function slot (slot 2) of their symbols
(%object-set 'fset 2 (lambda (name function) (%object-set name 2 function)))
(fset 'add1 (lambda (x) (%fixnum-add x 1)))
(fset 'make-adder (lambda (n) (lambda (x) (%fixnum-add x n))))
(setq counter 0)
(setq add10 (make-adder 10))
(fset 'fact (lambda (n) (if (%fixnum-equal n 0) 1 (%fixnum-mul n (fact (%fixnum-sub n 1))))))
(%set-macro 'when (lambda (form env) (cons 'if (cons (car (cdr form)) (cons (cons 'progn (cdr (cdr form))) '(nil))))))
(fset 'list (lambda (&rest items) items))
(when t (setq counter (fact 5)))
(%halt (%fixnum-sub counter (%fixnum-add (apply add10 (list (add1 0))) 67)))
