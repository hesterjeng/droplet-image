;; GNU Guix system image for DigitalOcean droplets.
;;
;; This wraps the shared operating-system (system.scm) in an image record.
;; Use it for INITIAL provisioning -- to birth the droplet. For ongoing
;; updates, prefer `guix deploy deploy.scm` instead of re-imaging.
;;
;; Build (with longleaf-channel already in your guix pull profile):
;;   guix system image image.scm
;;
;; Or for reproducibility, pin to channels:
;;   guix time-machine -C channels.scm -- system image image.scm
;;
;; The result is a compressed qcow2 file. Upload to DO via:
;;   doctl compute image create "guix-droplet" \
;;     --image-url "https://your-upload-url/image.qcow2" \
;;     --region nyc3
;;
;; Or upload through the DO dashboard: Images > Custom Images > Import.

(use-modules (gnu image)
             (gnu system image))

;; Pulls in the shared `droplet-os` definition (and its use-modules).
(include "system.scm")

;; Return an image record, not just an OS.
;; This gives us control over format and volatile-root.
(image-with-os
 (image
  (inherit mbr-disk-image)
  (name 'digital-ocean-droplet.qcow2)
  (format 'compressed-qcow2)
  ;; Persistent root -- changes survive reboot.
  (volatile-root? #f))
 droplet-os)
