;; Channels for building the DigitalOcean droplet image.
;; No nonguix needed -- VMs don't require proprietary firmware.

(cons*
 (channel
  (name 'longleaf)
  (url "https://github.com/hesterjeng/longleaf-channel")
  (branch "master"))
 %default-channels)
