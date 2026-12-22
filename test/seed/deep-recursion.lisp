;;;; Recursion 200000 deep, building a list that survives a collection.
(%object-set 'loop 2 (lambda (n acc) (if (%fixnum-equal n 0) acc (loop (%fixnum-sub n 1) (cons n acc)))))
(setq big (loop 200000 nil))
(%collect-garbage)
(%halt (car (cdr big)))
