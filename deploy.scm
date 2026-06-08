;; Declarative remote deployment for the DigitalOcean droplet.
;;
;; This wraps the shared operating-system (system.scm) in a machine record so
;; you can push system updates from your laptop over SSH -- no re-imaging.
;;
;; Usage (the droplet's IP comes from the DROPLET_IP env var, via direnv):
;;   guix deploy deploy.scm
;;
;; Pinned to channels for reproducibility:
;;   guix time-machine -C channels.scm -- deploy deploy.scm
;;
;; Each deploy creates a new system generation on the droplet with rollback
;; (guix system roll-back / pick an older generation in GRUB).

(use-modules (gnu machine)
             (gnu machine ssh))

;; Pulls in the shared `droplet-os` definition (and its use-modules).
(include "system.scm")

(list
 (machine
  (operating-system droplet-os)
  (environment managed-host-environment-type)
  (configuration
   (machine-ssh-configuration
    (host-name (or (getenv "DROPLET_IP")
                   (error "DROPLET_IP is not set -- run inside the direnv'd \
shell, or `export DROPLET_IP=...` before deploying.")))
    (system "x86_64-linux")
    ;; guix deploy authenticates as root; the image already authorizes this
    ;; key for root and opens port 22.
    (user "root")
    ;; No (identity ...): the deploy key has a passphrase, which guile-ssh
    ;; can't unlock from the file non-interactively. Authenticate via
    ;; ssh-agent instead -- run `ssh-add` once, then deploy.
    (port 22)))))
