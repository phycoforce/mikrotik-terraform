# ftp/telnet were enabled via RouterOS defaults when first imported; disabled
# deliberately post-migration (2026-07-30, security findings item 2).
# api/api-ssl disabled 2026-12-03 to match the router: the provider and
# scripts/dump-ids.sh use REST over www-ssl only. The "via api" sessions that
# accompany every REST login are RouterOS's internal API subsystem, not the
# 8728/8729 listeners — the router has run REST with both disabled since 2026-07-30.
#
# NOTE: routeros_ip_service cannot be imported in provider v1.99.1 (see
# imports.tf). These resources are adopted on first apply: the provider's
# create issues "set numbers=<name>" against the existing service row, and
# every value below matches live state, so the apply is a no-op on-device.

resource "routeros_ip_service" "ftp" {
  numbers  = "ftp"
  port     = 21
  disabled = true
}

resource "routeros_ip_service" "ssh" {
  numbers  = "ssh"
  port     = 22
  disabled = false
}

resource "routeros_ip_service" "telnet" {
  numbers  = "telnet"
  port     = 23
  disabled = true
}

resource "routeros_ip_service" "www" {
  numbers  = "www"
  port     = 80
  disabled = false
}

resource "routeros_ip_service" "www_ssl" {
  numbers     = "www-ssl"
  port        = 443
  certificate = routeros_system_certificate.webfig.name
  tls_version = "any"
  disabled    = false
}

resource "routeros_ip_service" "winbox" {
  numbers  = "winbox"
  port     = 8291
  disabled = false
}

resource "routeros_ip_service" "api" {
  numbers  = "api"
  port     = 8728
  disabled = true
}

resource "routeros_ip_service" "api_ssl" {
  numbers     = "api-ssl"
  port        = 8729
  certificate = "none"
  tls_version = "any"
  disabled    = true
}

# DELIBERATELY UNMANAGED: the ninth static service row, "reverse-proxy" — a
# RouterOS 7.22 built-in that fronts the 443 listener (live REST sessions,
# including this provider's own, show up attributed to it). It CANNOT be
# managed on provider 1.99.1: routeros_ip_service validates `numbers` against
# a fixed name list that predates this row ("Unexpected value:
# reverse-proxy"). Revisit on a provider upgrade. Live values 2026-07-30:
# port=443, certificate=none, tls-version=any, disabled=false. Do NOT disable
# it on-device: it carries the management sessions Terraform itself uses.

