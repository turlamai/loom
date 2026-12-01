#lang racket/base
;; Optional evaluation: install Validate separately, then run this file.
;; Not a runtime dependency or a replacement for Loom's model.
(require rackunit loom/model)
(module+ main
;; Resolve the optional collection only when this explicit trial is executed.
(define v:object (dynamic-require 'validate 'object))
(define v:field (dynamic-require 'validate 'field))
(define v:string-schema (dynamic-require 'validate 'string-schema))
(define v:ok? (dynamic-require 'validate 'ok?))
(define v:parse-safe (dynamic-require 'validate 'parse-safe))
(define v:err-errors (dynamic-require 'validate 'err-errors))
(define-model title-input [title string #t])
(define schema (v:object #:fields (list (v:field 'title (v:string-schema))) #:closed? #t))
(define (loom-ok? input) (null? (validate-model title-input input)))
(define (validate-ok? input) (v:ok? (v:parse-safe schema input)))
(for ([input (in-list (list (hasheq 'title "task") (hasheq)
                            (hasheq 'title 'null) (hasheq 'title 1)
                            (hasheq 'title "task" 'extra #t)))])
  (check-equal? (validate-ok? input) (loom-ok? input)))
;; Intentional incompatibility: normalized string keys vs strict symbol keys.
(check-false (loom-ok? (hash "title" "task")))
(check-true (validate-ok? (hash "title" "task")))
;; Loom reports every unknown key, whereas Validate returns one.
(define extras (hasheq 'title "task" 'z 1 'a 2))
(check-equal? (length (validate-model title-input extras)) 2)
(check-equal? (length (v:err-errors (v:parse-safe schema extras))) 1)
;; With a declared-field error, Validate does not report unknown keys.
(define mixed (hasheq 'title 1 'extra #t))
(check-equal? (length (validate-model title-input mixed)) 2)
(check-equal? (length (v:err-errors (v:parse-safe schema mixed))) 1)

)
