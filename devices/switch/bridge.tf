# Bridge

resource "routeros_interface_bridge" "br1" {
  name           = "BR1"
  protocol_mode  = "none"
  vlan_filtering = true

  lifecycle {
    prevent_destroy = true
  }
}

# Bridge ports

resource "routeros_interface_bridge_port" "ether1" {
  bridge    = routeros_interface_bridge.br1.name
  interface = routeros_interface_ethernet.ether1.name
  pvid      = 99
  comment   = "defconf"
}

resource "routeros_interface_bridge_port" "sfp_sfpplus1" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus1.name
  pvid        = 10
  frame_types = "admit-only-untagged-and-priority-tagged"
}

resource "routeros_interface_bridge_port" "sfp_sfpplus2" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus2.name
  frame_types = "admit-only-vlan-tagged"

  lifecycle {
    prevent_destroy = true
  }
}

# aionios (TrueNAS): untagged VLAN 20 for the NAS itself, plus tagged VLAN 50
# for the UniFi OS VM (10.0.50.241; on VLAN 99 until 2026-12-04). frame_types
# is pinned explicitly — with ingress filtering on, tagged 50 frames are
# dropped unless the port admits tagged frames AND is a vlan50 member.
resource "routeros_interface_bridge_port" "sfp_sfpplus4" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus4.name
  pvid        = 20
  frame_types = "admit-all"
}

# k8s nodes (logos/pneuma/ontos): untagged VLAN 20, plus tagged VLANs for the
# Multus macvlan attachments (VLAN 40 for Home Assistant). frame_types =
# "admit-all" is the RouterOS default but is pinned so nobody tightens it:
# admit-only-untagged would silently drop the tagged Multus frames while
# VLAN 20 kept working.
resource "routeros_interface_bridge_port" "sfp_sfpplus5" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus5.name
  pvid        = 20
  frame_types = "admit-all"
}

resource "routeros_interface_bridge_port" "sfp_sfpplus6" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus6.name
  pvid        = 20
  frame_types = "admit-all"
}

resource "routeros_interface_bridge_port" "sfp_sfpplus7" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus7.name
  pvid        = 20
  frame_types = "admit-all"
}

resource "routeros_interface_bridge_port" "sfp_sfpplus8" {
  bridge      = routeros_interface_bridge.br1.name
  interface   = routeros_interface_ethernet.sfp_sfpplus8.name
  pvid        = 20
  frame_types = "admit-only-untagged-and-priority-tagged"
}

# Bridge VLANs (static entries only; VLANs 1, 10 and 20 also exist as dynamic
# "added by pvid" rows and are intentionally not managed here)

resource "routeros_interface_bridge_vlan" "vlan10" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["10"]
  tagged   = [routeros_interface_ethernet.sfp_sfpplus2.name]
}

resource "routeros_interface_bridge_vlan" "vlan20" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["20"]
  tagged   = [routeros_interface_ethernet.sfp_sfpplus2.name]
}

resource "routeros_interface_bridge_vlan" "vlan30" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["30"]
  tagged   = [routeros_interface_ethernet.sfp_sfpplus2.name]
}

resource "routeros_interface_bridge_vlan" "vlan40" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["40"]
  tagged = [
    routeros_interface_ethernet.sfp_sfpplus2.name,
    routeros_interface_ethernet.sfp_sfpplus5.name,
    routeros_interface_ethernet.sfp_sfpplus6.name,
    routeros_interface_ethernet.sfp_sfpplus7.name,
  ]
}

# UniFi VLAN (added 2026-12-04): uplink to the router and aionios (UniFi OS
# VM). BR1 is deliberately NOT tagged -- the switch has no address on this
# VLAN and never sees its traffic on the CPU.
resource "routeros_interface_bridge_vlan" "vlan50" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["50"]
  tagged = [
    routeros_interface_ethernet.sfp_sfpplus2.name,
    routeros_interface_ethernet.sfp_sfpplus4.name,
  ]
}

# Management VLAN -- BR1 itself is tagged so BASE_VLAN stays reachable.
# sfp5-7 carry the k8s nodes' Multus VLAN 99 attachment, which is due to be
# removed once the UniFi controller has fully moved off the cluster. sfp4
# (aionios) left VLAN 99 on 2026-12-04 when the UniFi OS VM moved to VLAN 50.
resource "routeros_interface_bridge_vlan" "vlan99" {
  bridge   = routeros_interface_bridge.br1.name
  vlan_ids = ["99"]
  tagged = [
    routeros_interface_bridge.br1.name,
    routeros_interface_ethernet.sfp_sfpplus2.name,
    routeros_interface_ethernet.sfp_sfpplus5.name,
    routeros_interface_ethernet.sfp_sfpplus6.name,
    routeros_interface_ethernet.sfp_sfpplus7.name,
  ]

  lifecycle {
    prevent_destroy = true
  }
}
