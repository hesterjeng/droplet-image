;; Rolling package definition for the longleaf daemon.
;;
;; Builds whatever commit is currently HEAD in ~/Projects/longleaf -- no
;; version bumps, no source hashes. A `git commit' in that repo IS the
;; version: this reads HEAD at evaluation time and builds that exact commit
;; via git-checkout (content-addressed, reproducible, and no `git push'
;; required since it clones the local repo).
;;
;; We load the app repo's own package definition (longleaf.scm) for the build
;; recipe (build system, inputs, phases -- including install-html-ui) and
;; override only the source + version, so "how to build" stays in ONE place:
;; the repo itself (shared with `guix build -f longleaf.scm' and the
;; `guix shell' dev flow). The recipe's *source* is irrelevant here -- always
;; replaced by local HEAD -- but everything else is reused.
;;
;; (The longleaf package def in the longleaf channel is retired/commented out;
;; this is now the single consumer of the repo recipe.)

(use-modules (gnu packages)        ; specification->package
             (guix packages)
             (guix git)
             (guix gexp)
             (guix utils)
             (ice-9 popen)
             (ice-9 rdelim))

(define %longleaf-dir "/home/john/Projects/longleaf")

(define (git-output dir . args)
  "Run `git -C DIR ARGS...' and return its first output line, trimmed."
  (let* ((cmd  (string-append "git -C " dir " " (string-join args " ")))
         (port (open-input-pipe cmd))
         (out  (read-line port)))
    (unless (zero? (status:exit-val (close-pipe port)))
      (error "git failed:" cmd))
    (string-trim-both out)))

(define %longleaf-commit (git-output %longleaf-dir "rev-parse" "HEAD"))

;; Version follows git: nearest tag + commits-since + short SHA, e.g.
;; v1.4.0-188-gb1ab449. No --dirty: git-checkout always builds the clean HEAD
;; commit (working-tree changes are ignored), so the label reflects the commit
;; that is actually built, not incidental churn in tracked dirs like data/.
(define %longleaf-version (git-output %longleaf-dir "describe"
                                      "--always" "--tags"))

(define longleaf
  ;; primitive-load evaluates longleaf.scm and returns the value of its last
  ;; top-level form -- which is the (package ...) record. So `base' IS the
  ;; repo's package object, including its install-html-ui phase and #:tests? #f.
  (let ((base (primitive-load (string-append %longleaf-dir "/longleaf.scm"))))
    (package
      (inherit base)
      (version %longleaf-version)
      (source (git-checkout (url %longleaf-dir)
                            (commit %longleaf-commit))))))

;; Trailing expression so `guix build -f longleaf-package.scm' works. Harmless
;; when this file is `include'd into system.scm (evaluates to the package,
;; value discarded at top level).
longleaf
