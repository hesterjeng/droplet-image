;; Rolling package definition for the longleaf daemon.
;;
;; Builds whatever commit is currently HEAD in ~/Projects/longleaf -- no
;; version bumps, no source hashes. A `git commit' in that repo IS the
;; version: this reads HEAD at evaluation time and builds that exact commit
;; via git-checkout (content-addressed, reproducible, and no `git push'
;; required since it clones the local repo).
;;
;; We inherit the channel's `longleaf' package for the build recipe (build
;; system, inputs, phases) and override only the source + version, so "how to
;; build" stays in one place (shared with the `guix shell -m manifest' dev
;; flow). The channel package's *source* is irrelevant here -- always replaced
;; by local HEAD -- but its recipe is reused.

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
  (let ((base (specification->package "longleaf")))
    (package
      (inherit base)
      (version %longleaf-version)
      (source (git-checkout (url %longleaf-dir)
                            (commit %longleaf-commit)))
      ;; The dune project doesn't install the static web assets, so the
      ;; `serve' command can't find html-ui/ from an arbitrary cwd. Install it
      ;; into the package output so the service can point --static-dir at an
      ;; immutable, commit-pinned store path: <out>/share/longleaf/html-ui.
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:phases phases #~%standard-phases)
          #~(modify-phases #$phases
              (add-after 'install 'install-html-ui
                (lambda* (#:key outputs #:allow-other-keys)
                  (let* ((out (assoc-ref outputs "out"))
                         (dst (string-append out "/share/longleaf/html-ui")))
                    (when (file-exists? "html-ui")
                      (mkdir-p (dirname dst))
                      (copy-recursively "html-ui" dst))))))))))))

;; Trailing expression so `guix build -f longleaf-package.scm' works. Harmless
;; when this file is `include'd into system.scm (evaluates to the package,
;; value discarded at top level).
longleaf
