# Site-to-site WireGuard to the Hetzner VPS (added 2026-12-05)
#
# A routed L3 link, deliberately NOT a VLAN: the VPS is its own zone behind
# this router's firewall rather than an L2 neighbour of SERVER_VLAN. Transit
# network 10.255.0.0/30 — router .1, VPS .2. The VPS side (wg0, systemd-networkd)
# lives in ~/Documents/vps and is deployed by Ansible.
#
# Trust model: the VPS is internet-facing in someone else's datacentre and runs
# a public proxy + Tailscale exit node, so it is LESS trusted than home. wg-vps
# is a member of no interface list — not VLAN (no DNS/DHCP/internet through
# home), not MGMT (no router admin). TRUSTED may open connections to the VPS;
# anything the VPS opens toward home is dropped by the dedicated
# "Drop VPS-initiated traffic" rule in firewall.tf, which does not depend on
# the terminal forward drop being enabled.
#
# Direction: home always initiates. The WAN address is dynamic PPPoE, so the
# peer carries the VPS endpoint and a persistent keepalive; the VPS has no
# endpoint for us and learns it by roaming. listen_port is required by the
# provider but nothing listens publicly: the handshake replies come back as
# conntrack-established and are accepted by input rule 1, while unsolicited
# WAN packets to it hit the input terminal drop.
#
# private_key is omitted on purpose: RouterOS generates it on create and it
# only ever exists on-device and in (gitignored, local) state. Only the public
# key leaves — see the output below.
#
# MTU 1420: PPPoE MTU is 1492, WireGuard over IPv4 costs 60 bytes, so anything
# up to 1432 fits; 1420 matches the VPS end.

resource "routeros_interface_wireguard" "wg_vps" {
  name        = "wg-vps"
  listen_port = 51820
  mtu         = "1420"
  comment     = "Site-to-site to Hetzner VPS"
}

resource "routeros_ip_address" "wg_vps" {
  address   = "10.255.0.1/30"
  interface = routeros_interface_wireguard.wg_vps.name
  network   = "10.255.0.0"
}

# The VPS. Its public key comes from wg0 on the VPS (keypair generated there by
# Ansible; a VPS rebuild means a new key here). allowed_address is the VPS's
# tunnel address only — never a default route — so nothing on the router can
# be hijacked into the tunnel. The PSK adds a symmetric layer to the handshake
# (post-quantum resistance); see var.wg_vps_psk.
# name is pinned: RouterOS auto-names unnamed peers, which would otherwise
# show as drift.
resource "routeros_interface_wireguard_peer" "vps" {
  name                 = "german-vps"
  interface            = routeros_interface_wireguard.wg_vps.name
  public_key           = "AtK59COKdoY2z0GByx5/Y4rEPKkfV1qMac9q13vzz0Q="
  preshared_key        = var.wg_vps_psk
  endpoint_address     = "91.98.64.214"
  endpoint_port        = "51820"
  allowed_address      = ["${routeros_ip_dns_record.vps_internal.address}/32"]
  persistent_keepalive = "25s"
  comment              = "Hetzner VPS (german-vps)"
}

output "wg_vps_public_key" {
  description = "Router's WireGuard public key — goes into the VPS's wg0 [WireGuardPeer]."
  value       = routeros_interface_wireguard.wg_vps.public_key
}
