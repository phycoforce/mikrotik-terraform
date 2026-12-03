# Firewall filter — 2 static rules, both in chain=input. Added 2026-12-03;
# before this the switch had no filter rules at all.
#
# The UniFi OS VM (192.168.0.241, on aionios) sits on BASE_VLAN, the same L2
# segment as this switch's management address, so the router's filter cannot
# stand between them. These rules give the VM ping and nothing else: SSH,
# WinBox, WebFig and REST from .241 are dropped. Every other source is
# unaffected — TRUSTED (routed via the router's "Trusted VLAN to EdgeSwitch
# mgmt" rule), the router itself and laptop recovery on ether1 keep full
# access. The chain only sees traffic addressed to the switch CPU, so
# hardware-offloaded bridging is unaffected. MAC-Telnet/MAC-WinBox are L2 and
# not covered (see tools.tf, kept on BASE for ether1 recovery).
#
# THIS FILE IS ORDINAL, same as the router's firewall.tf: the accept must sit
# above the drop. Two independent resources are created in parallel, so the
# order is asserted by routeros_move_items below rather than left to
# creation order.

# 1
resource "routeros_ip_firewall_filter" "input_accept_unifi_icmp" {
  chain       = "input"
  action      = "accept"
  comment     = "UniFi VM: ICMP to switch"
  protocol    = "icmp"
  src_address = "192.168.0.241"
}

# 2
resource "routeros_ip_firewall_filter" "input_drop_unifi" {
  chain       = "input"
  action      = "drop"
  comment     = "UniFi VM: drop other switch access"
  src_address = "192.168.0.241"
}

# The last sequence element is the anchor: the provider moves every other id
# to sit immediately before it. See the router's firewall.tf for the full
# provider-behaviour notes (no importer, create always sends one move, read
# only checks relative order of the listed ids).
resource "routeros_move_items" "firewall_filter_order" {
  resource_path = "/ip/firewall/filter"

  sequence = [
    routeros_ip_firewall_filter.input_accept_unifi_icmp.id, # 1
    routeros_ip_firewall_filter.input_drop_unifi.id,        # 2 (anchor)
  ]

  depends_on = [
    routeros_ip_firewall_filter.input_accept_unifi_icmp,
    routeros_ip_firewall_filter.input_drop_unifi,
  ]
}
