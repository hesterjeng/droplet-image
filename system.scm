;; Shared operating-system definition for the DigitalOcean droplet.
;;
;; This is the single source of truth for the system. It is `include`d by:
;;   - image.scm  -> wraps it in an image record   (initial provisioning)
;;   - deploy.scm -> wraps it in a machine record   (ongoing `guix deploy`)
;;
;; Don't evaluate this file directly; build/deploy via image.scm or deploy.scm.

(use-modules (gnu))

(use-service-modules networking ssh web base)
(use-package-modules ssh)

;; Rolling `longleaf` package, built from the current HEAD of
;; ~/Projects/longleaf. Defined separately so the git-reading logic stays out
;; of the OS definition.
(include "longleaf-package.scm")

(define droplet-os
  (operating-system
    (host-name "guix-droplet-live")
    (timezone "Etc/UTC")
    (locale "en_US.utf8")

    ;; No proprietary firmware needed on a VM.
    (firmware '())

    ;; Serial console for the DO web console.
    (kernel-arguments '("console=ttyS0,115200"))

    ;; GRUB in BIOS/MBR mode -- DO uses legacy boot.
    (bootloader (bootloader-configuration
                 (bootloader grub-bootloader)
                 (targets '("/dev/vda"))
                 (terminal-outputs '(console serial))))

    ;; Virtio drivers for KVM (what DO runs on).
    (initrd-modules (cons* "virtio_scsi"
                           "virtio_pci"
                           "virtio_blk"
                           "virtio_net"
                           %base-initrd-modules))

    ;; Root on the virtio disk.
    (file-systems (cons (file-system
                          (mount-point "/")
                          (device "/dev/vda1")
                          (type "ext4"))
                        %base-file-systems))

    ;; User account.
    (users (cons* (user-account
                    (name "john")
                    (comment "John")
                    (group "users")
                    (home-directory "/home/john")
                    (supplementary-groups '("wheel")))
                  %base-user-accounts))

    ;; Server packages.
    (packages
     (append (list
              ;; Shell & editor
              (specification->package "tmux")
              (specification->package "vim")
              (specification->package "less")
              (specification->package "bash-completion")

              ;; Networking & web
              (specification->package "nginx")
              (specification->package "curl")
              (specification->package "wget")
              (specification->package "openssh")
              (specification->package "certbot")
              (specification->package "mosh")
              (specification->package "rsync")
              (specification->package "nmap")

              ;; Monitoring & debugging
              (specification->package "htop")
              (specification->package "btop")
              (specification->package "ncdu")
              (specification->package "strace")
              (specification->package "lsof")
              (specification->package "tree")
              (specification->package "neofetch")

              ;; Data & text processing
              (specification->package "jq")
              (specification->package "ripgrep")
              (specification->package "gawk")
              (specification->package "sed")

              ;; Development
              (specification->package "git")
              (specification->package "make")
              (specification->package "gcc-toolchain")
              (specification->package "pkg-config")
              (specification->package "direnv")
              (specification->package "gmp")

              ;; OCaml / Longleaf dev environment (from
              ;; ~/Projects/longleaf/manifest.scm; gcc-toolchain, make,
              ;; direnv, gmp, tmux, coreutils, bash already provided above).
              (specification->package "ocaml")
              (specification->package "ocaml-findlib")
              (specification->package "dune")
              (specification->package "ocaml-lsp-server")
              (specification->package "ocamlformat")
              (specification->package "ocaml-nlopt")
              (specification->package "ocaml-ptime")
              (specification->package "ocaml-ppx-yojson-conv-lib")
              (specification->package "ocaml-ppx-deriving")
              (specification->package "ocaml-ppx-variants-conv")
              (specification->package "ocaml-ppx-fields-conv")
              (specification->package "ocaml-ppx-hash")
              (specification->package "ocaml-ppx-compare")
              (specification->package "ocaml-cmdliner")
              (specification->package "ocaml-backoff")
              (specification->package "ocaml-graph")
              (specification->package "ocaml-eio-main")
              (specification->package "ocaml-tacaml")
              (specification->package "ocaml-saturn")
              (specification->package "ocaml-fileutils")
              (specification->package "ocaml-yojson")
              (specification->package "ocaml-uuidm")
              (specification->package "ocaml-tyxml")
              (specification->package "ocaml-cohttp-eio")
              (specification->package "ocaml-ppx-yojson-conv")
              (specification->package "ocaml-tls")
              (specification->package "ocaml-x509")
              (specification->package "ocaml-ca-certs")
              (specification->package "ocaml-mirage-crypto-rng")
              (specification->package "ocaml-tls-eio")
              (specification->package "ocaml-base64")
              ;; nlopt is propagated by ocaml-nlopt; listing it explicitly
              ;; pulls a second, differently-built nlopt@2.10.0 and the two
              ;; collide in the profile. Let ocaml-nlopt provide it.
              (specification->package "ocaml-multicore-magic")

              ;; The longleaf application itself -- rolling build from the
              ;; current HEAD of ~/Projects/longleaf (see longleaf-package.scm).
              longleaf

              ;; massive-relay -- WebSocket relay that shares a single Polygon/
              ;; Massive upstream connection across local strategies. Unlike
              ;; longleaf, it is a "done", pinned package from the longleaf
              ;; channel (gnu/packages/longleaf.scm), not a rolling local build.
              ;; It reads the system CA bundle at runtime (nss-certs, below).
              (specification->package "massive-relay")

              ;; Compression
              (specification->package "gzip")
              (specification->package "unzip")
              (specification->package "bzip2")

              ;; Python (for scripting / finance tools from longleaf).
              ;; Just `python` (provides python3); python-wrapper is omitted --
              ;; it only adds a bare `python` -> python3 symlink and currently
              ;; propagates an older python that conflicts with this one.
              (specification->package "python")

              ;; Disk management. cloud-utils provides growpart, used to
              ;; grow /dev/vda1 to fill the full disk after provisioning a
              ;; larger droplet:  sudo growpart /dev/vda 1 && resize2fs /dev/vda1
              (specification->package "parted")
              (specification->package "cloud-utils")

              ;; System
              (specification->package "glibc-locales")

              ;; System CA certificates. Provides
              ;; /etc/ssl/certs/ca-certificates.crt, which massive-relay reads
              ;; directly to build its TLS trust store for the upstream
              ;; Polygon/Massive connection (lib/https.ml). Without this, the
              ;; relay's TLS handshake fails with no system CAs found.
              (specification->package "nss-certs"))
             %base-packages))

    ;; Services.
    (services
     (append (list
              ;; DHCP -- DO assigns addresses this way.
              (service dhcpcd-service-type)

              ;; direnv shell hook. Without `guix home` there is no per-user
              ;; bashrc management, but Guix's default ~/.bashrc sources every
              ;; /etc/bashrc.d/*.sh in interactive shells. etc-bashrc-d-service
              ;; is already part of %base-services, so extend it to drop in a
              ;; direnv.sh. The `direnv` binary is in the system profile
              ;; (packages list above) and thus on PATH when this is sourced.
              (simple-service 'direnv-bashrc-d etc-bashrc-d-service-type
                              (list (plain-file "direnv.sh"
                                     "eval \"$(direnv hook bash)\"\n")))

              ;; SSH with key-only auth. Your ed25519 public key is baked
              ;; into the image at build time.
              (service openssh-service-type
                       (openssh-configuration
                        (openssh openssh-sans-x)
                        (permit-root-login 'prohibit-password)
                        (password-authentication? #f)
                        (authorized-keys
                         `(("john" ,(local-file
                                     "/home/john/.ssh/id_ed25519.pub"))
                           ("root" ,(local-file
                                     "/home/john/.ssh/id_ed25519.pub"))))))

              ;; Nginx -- starts with default config; configure via
              ;; (nginx-configuration (server-blocks ...)) when ready.
              (service nginx-service-type)

              ;; No longleaf daemon service: longleaf is run MANUALLY over SSH
              ;; (tmux for session survival), e.g.
              ;;   longleaf serve 2>&1 | tee "logs/longleaf_$(date +%F_%T).log"
              ;; with config (keys, port) supplied by a project .envrc + direnv.
              ;; The longleaf binary is still installed system-wide (see the
              ;; packages list above), so it is on PATH after deploy. Reach a
              ;; manually-started daemon via the nginx reverse proxy or an SSH
              ;; tunnel (it binds 127.0.0.1, so it is not firewall-exposed).

              ;; NTP time sync.
              (service ntp-service-type)

              ;; Firewall -- allow SSH, HTTP, HTTPS, drop everything else.
              (service iptables-service-type
                       (iptables-configuration
                        (ipv4-rules (plain-file "iptables.rules" "*filter
:INPUT ACCEPT [0:0]
:FORWARD DROP [0:0]
:OUTPUT ACCEPT [0:0]
-A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
-A INPUT -i lo -j ACCEPT
-A INPUT -p icmp -j ACCEPT
-A INPUT -p tcp --dport 22 -j ACCEPT
-A INPUT -p udp --dport 60000:61000 -j ACCEPT
-A INPUT -p tcp --dport 80 -j ACCEPT
-A INPUT -p tcp --dport 443 -j ACCEPT
-A INPUT -j DROP
COMMIT
"))
                        (ipv6-rules (plain-file "ip6tables.rules" "*filter
:INPUT ACCEPT [0:0]
:FORWARD DROP [0:0]
:OUTPUT ACCEPT [0:0]
-A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
-A INPUT -i lo -j ACCEPT
-A INPUT -p ipv6-icmp -j ACCEPT
-A INPUT -p tcp --dport 22 -j ACCEPT
-A INPUT -p udp --dport 60000:61000 -j ACCEPT
-A INPUT -p tcp --dport 80 -j ACCEPT
-A INPUT -p tcp --dport 443 -j ACCEPT
-A INPUT -j DROP
COMMIT
"))))

             )
             ;; Authorize this laptop's signing key so the droplet's
             ;; guix-daemon accepts store items from `guix deploy`. Kept
             ;; alongside the default build-farm keys (so substitutes from
             ;; ci.guix.gnu.org still work). This is the declarative form of
             ;; `guix archive --authorize`, and survives reconfigure/deploy.
             (modify-services %base-services
               (guix-service-type
                config =>
                (guix-configuration
                 (inherit config)
                 (authorized-keys
                  (cons (local-file "/etc/guix/signing-key.pub")
                        %default-authorized-guix-keys)))))))))
