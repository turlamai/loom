#lang info
(define collection 'multi)
(define deps '("base" "web-server-lib" "net-lib" "db-lib" "crypto-lib" "rfc6455"))
(define build-deps '("rackunit-lib" "scribble-lib" "racket-doc"))
(define pkg-desc "Racket-first full-stack web framework (development prototype)")
(define version "0.0.2")
(define license 'MIT)
