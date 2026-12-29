# IP pools
# One pool per VLAN. Every pool is a single contiguous range; the provider
# models ranges as a list. next_pool and comment are unset on every pool.

resource "routeros_ip_pool" "trusted_pool" {
  name   = "TRUSTED_POOL"
  ranges = ["10.0.10.2-10.0.10.200"]
}

resource "routeros_ip_pool" "server_pool" {
  name   = "SERVER_POOL"
  ranges = ["10.0.20.10-10.0.20.200"]
}

resource "routeros_ip_pool" "untrusted_pool" {
  name   = "UNTRUSTED_POOL"
  ranges = ["10.0.30.2-10.0.30.254"]
}

resource "routeros_ip_pool" "base_pool" {
  name   = "BASE_POOL"
  ranges = ["192.168.0.11-192.168.0.240"]
}

resource "routeros_ip_pool" "iot_pool" {
  name   = "IOT_POOL"
  ranges = ["10.0.40.2-10.0.40.240"]
}

# .241 and up stay outside the pool for the UniFi OS VM's static address.
resource "routeros_ip_pool" "unifi_pool" {
  name   = "UNIFI_POOL"
  ranges = ["10.0.50.2-10.0.50.240"]
}

# DHCP servers
# One server per VLAN interface, each bound to that VLAN's pool.
#
# lease_time (30m), authoritative, use_radius (no) and address_lists (empty)
# are all at their RouterOS defaults and carry the provider's
# AlwaysPresentNotUserProvided diff suppression, so they stay unset.
#
# EXCEPTION: dynamic_lease_identifiers IS set even though "client-mac,client-id"
# is the RouterOS default. The provider's schema for this attribute has no
# DiffSuppressFunc, so the value the import reads back into state would plan as
# a change to "" against an empty config and reset it on-device.

resource "routeros_ip_dhcp_server" "trusted_dhcp" {
  name                      = "TRUSTED_DHCP"
  address_pool              = routeros_ip_pool.trusted_pool.name
  interface                 = routeros_interface_vlan.trusted_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

resource "routeros_ip_dhcp_server" "server_dhcp" {
  name                      = "SERVER_DHCP"
  address_pool              = routeros_ip_pool.server_pool.name
  interface                 = routeros_interface_vlan.server_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

resource "routeros_ip_dhcp_server" "untrusted_dhcp" {
  name                      = "UNTRUSTED_DHCP"
  address_pool              = routeros_ip_pool.untrusted_pool.name
  interface                 = routeros_interface_vlan.untrusted_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

resource "routeros_ip_dhcp_server" "base_dhcp" {
  name                      = "BASE_DHCP"
  address_pool              = routeros_ip_pool.base_pool.name
  interface                 = routeros_interface_vlan.base_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

resource "routeros_ip_dhcp_server" "iot_dhcp" {
  name                      = "IOT_DHCP"
  address_pool              = routeros_ip_pool.iot_pool.name
  interface                 = routeros_interface_vlan.iot_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

resource "routeros_ip_dhcp_server" "unifi_dhcp" {
  name                      = "UNIFI_DHCP"
  address_pool              = routeros_ip_pool.unifi_pool.name
  interface                 = routeros_interface_vlan.unifi_vlan.name
  dynamic_lease_identifiers = "client-mac,client-id"
}

# DHCP networks
# Standalone rows keyed on the subnet, not on a DHCP server. TRUSTED and SERVER
# also hand out PXE/netboot.xyz pointers (next_server is aionios, 10.0.20.10).
#
# NOTE: IOT deliberately hands out public resolvers (1.1.1.1, 8.8.8.8) instead
# of the router — IoT clients do not use the router's DoH resolver. NextDNS
# filtering could block the cloud services IoT devices depend on, and their own
# VLAN is the containment instead. Exceptions are per device and opt-in: a lease
# that should resolve through the router carries the iot_router_dns option
# (below). The LG TV is the only one so far.

resource "routeros_ip_dhcp_server_network" "trusted" {
  address        = "10.0.10.0/24"
  gateway        = "10.0.10.1"
  dns_server     = ["10.0.10.1"]
  boot_file_name = "netboot.xyz.efi"
  next_server    = "10.0.20.10"
}

resource "routeros_ip_dhcp_server_network" "server" {
  address        = "10.0.20.0/24"
  gateway        = "10.0.20.1"
  dns_server     = ["10.0.20.1"]
  boot_file_name = "netboot.xyz.efi"
  next_server    = "10.0.20.10"
}

resource "routeros_ip_dhcp_server_network" "untrusted" {
  address    = "10.0.30.0/24"
  gateway    = "10.0.30.1"
  dns_server = ["10.0.30.1"]
}

resource "routeros_ip_dhcp_server_network" "iot" {
  address    = "10.0.40.0/24"
  gateway    = "10.0.40.1"
  dns_server = ["1.1.1.1", "8.8.8.8"]
}

resource "routeros_ip_dhcp_server_network" "base" {
  address    = "192.168.0.0/24"
  gateway    = "192.168.0.1"
  dns_server = ["192.168.0.1"]
}

# UNIFI also hands UniFi devices the controller address via option 43 (below),
# so a factory-reset AP finds the UniFi OS VM without L2 discovery.
resource "routeros_ip_dhcp_server_network" "unifi" {
  address     = "10.0.50.0/24"
  gateway     = "10.0.50.1"
  dns_server  = ["10.0.50.1"]
  dhcp_option = [routeros_ip_dhcp_server_option.unifi_controller.name]
}

# DHCP options

# Option 43, Ubiquiti format (added 2026-12-03): sub-option 0x01, length 0x04,
# then the controller IPv4 as hex, derived from unifi.internal in dns.tf so a
# re-address is a one-line change there (10.0.50.241 -> 0x01040a0032f1). Not
# forced: RouterOS sends it only to clients that request option 43, which
# UniFi devices do; already-adopted devices ignore it.
resource "routeros_ip_dhcp_server_option" "unifi_controller" {
  name = "unifi-controller"
  code = 43
  value = format("0x0104%s", join("", [
    for octet in split(".", routeros_ip_dns_record.unifi_internal.address) : format("%02x", tonumber(octet))
  ]))
}

# Option 6 (DNS servers), the router's IOT address (added 2026-12-12). It is
# attached to individual IOT leases, never to the IOT network (see the NOTE
# above). A quoted IP is sent as four bytes. Not forced: every DHCP client
# requests option 6.
#
# A lease's option 6 overrides the network's own dns-server field (which still
# hands out 1.1.1.1/8.8.8.8). The RouterOS 7.25 manual only states lease >
# server > network precedence for option lists. The dns-server case was
# verified on 7.25.1 on 2026-12-12: the TV's lease got 10.0.40.1, and its DNS
# went to the router.
resource "routeros_ip_dhcp_server_option" "iot_router_dns" {
  name  = "iot-router-dns"
  code  = 6
  value = "'${routeros_ip_dhcp_server_network.iot.gateway}'"
}

# Static DHCP leases
# Only static leases are managed; the dynamic:true leases on the live device
# are not (and must not be) under Terraform management.
#
# host_name, class_id and every active_* attribute are read-only and are
# therefore not expressed here.

# TRUSTED_DHCP

# No comment on-device. Same MAC as the 10.0.40.12 IOT lease below, so this is
# one dual-homed device pinned on both VLANs.
resource "routeros_ip_dhcp_server_lease" "trusted_85" {
  address     = "10.0.10.85"
  mac_address = "80:8A:F7:0B:D7:C2"
  client_id   = "1:80:8a:f7:b:d7:c2"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
}

# No comment on-device.
resource "routeros_ip_dhcp_server_lease" "trusted_9" {
  address     = "10.0.10.9"
  mac_address = "48:B0:2D:54:0B:E4"
  client_id   = "1:48:b0:2d:54:b:e4"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
}

# No comment on-device.
resource "routeros_ip_dhcp_server_lease" "trusted_2" {
  address     = "10.0.10.2"
  mac_address = "00:04:4B:CE:5C:F0"
  client_id   = "1:0:4:4b:ce:5c:f0"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
}

# GMKtec K12 Static Lease (added 2026-11-10, re-pinned 2026-11-11 and
# 2026-11-13 after wifi card swaps changed its MAC) — on wifi; same address it
# last held dynamically. Matched on MAC only (no client-id), like the Roomba
# lease. This MAC is the K12's internal MT7922 card. It became the backup
# adapter on 2026-11-19, when a second wifi adapter was added (see
# trusted_gmktec_k12_29). As of 2026-12-15 the card is disabled in the BIOS, so
# this lease is dormant and the K12 cannot fall back to it, whatever the
# on-device comment says. Firewall rules aimed at the K12 (13a4) target .29
# only; revisit them if this card is re-enabled.
resource "routeros_ip_dhcp_server_lease" "trusted_gmktec_k12" {
  address     = "10.0.10.10"
  mac_address = "44:F7:9F:0E:12:59"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
  comment     = "GMKtec K12 Backup"
}

# GMKtec K12 second wifi adapter (added 2026-11-19), a Netgear A9000
# (mt7925u) and the K12's only active adapter. It is pinned at the address it
# held dynamically, MAC only, same as the lease above. The LG TV's Kodi bridge
# rule (13a4 in firewall.tf) targets this address.
resource "routeros_ip_dhcp_server_lease" "trusted_gmktec_k12_29" {
  address     = "10.0.10.29"
  mac_address = "28:94:01:D1:84:C1"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
  comment     = "GMKtec K12"
}

# Steam Machine Static Lease — created on the router outside Terraform (its MAC
# and client-id were last re-pointed on 2026-12-16) and adopted here on
# 2026-12-28 through an import block (imports.tf). Its host-name reads
# "steamdeck".
resource "routeros_ip_dhcp_server_lease" "trusted_steam_machine" {
  address     = "10.0.10.38"
  mac_address = "B4:2F:03:DE:3F:F9"
  client_id   = "1:b4:2f:3:de:3f:f9"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
  comment     = "Steam Machine"
}

# WunderbaumJr Static Lease (added 2026-12-29) — same address it already held.
# Matched on MAC only (no client-id), like the K12 leases above.
resource "routeros_ip_dhcp_server_lease" "trusted_wunderbaumjr" {
  address     = "10.0.10.7"
  mac_address = "4C:23:38:06:30:DD"
  server      = routeros_ip_dhcp_server.trusted_dhcp.name
  comment     = "WunderbaumJr"
}

# SERVER_DHCP — the Kubernetes nodes (PXE-booted via the netboot.xyz pointers
# on the 10.0.20.0/24 network above)

resource "routeros_ip_dhcp_server_lease" "server_aionios" {
  address     = "10.0.20.10"
  mac_address = "F8:F2:1E:79:D5:F0"
  client_id   = "1:f8:f2:1e:79:d5:f0"
  server      = routeros_ip_dhcp_server.server_dhcp.name
  comment     = "aionios"
}

resource "routeros_ip_dhcp_server_lease" "server_logos" {
  address     = "10.0.20.2"
  mac_address = "58:47:CA:7F:09:75"
  client_id   = "1:58:47:ca:7f:9:75"
  server      = routeros_ip_dhcp_server.server_dhcp.name
  comment     = "logos"
}

resource "routeros_ip_dhcp_server_lease" "server_ontos" {
  address     = "10.0.20.3"
  mac_address = "58:47:CA:7F:03:3D"
  client_id   = "1:58:47:ca:7f:3:3d"
  server      = routeros_ip_dhcp_server.server_dhcp.name
  comment     = "ontos"
}

resource "routeros_ip_dhcp_server_lease" "server_pneuma" {
  address     = "10.0.20.4"
  mac_address = "58:47:CA:7F:09:71"
  client_id   = "1:58:47:ca:7f:9:71"
  server      = routeros_ip_dhcp_server.server_dhcp.name
  comment     = "pneuma"
}

# UNTRUSTED_DHCP

resource "routeros_ip_dhcp_server_lease" "untrusted_aarons_kindle" {
  address     = "10.0.30.15"
  mac_address = "78:A0:3F:C0:80:7A"
  client_id   = "1:78:a0:3f:c0:80:7a"
  server      = routeros_ip_dhcp_server.untrusted_dhcp.name
  comment     = "Aaron's Kindle"
}

resource "routeros_ip_dhcp_server_lease" "untrusted_alexs_kindle" {
  address     = "10.0.30.18"
  mac_address = "20:BE:B8:B0:77:6C"
  client_id   = "1:20:be:b8:b0:77:6c"
  server      = routeros_ip_dhcp_server.untrusted_dhcp.name
  comment     = "Alex's Kindle"
}

# UNIFI_DHCP

# U7 Pro AP on UNIFI_VLAN (added 2026-12-04) — same host part it had on BASE
# (192.168.0.13, its lease there until the move). Matched on MAC only.
resource "routeros_ip_dhcp_server_lease" "unifi_u7_pro" {
  address     = "10.0.50.13"
  mac_address = "9C:05:D6:3C:85:F1"
  server      = routeros_ip_dhcp_server.unifi_dhcp.name
  comment     = "U7 Pro AP"
}

# IOT_DHCP

# No comment on-device. Same MAC as the 10.0.10.85 TRUSTED lease above.
resource "routeros_ip_dhcp_server_lease" "iot_12" {
  address     = "10.0.40.12"
  mac_address = "80:8A:F7:0B:D7:C2"
  client_id   = "1:80:8a:f7:b:d7:c2"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
}

# No comment on-device; host-name reads Roomba-80B5042052516800. This is the one
# static lease with no client-id — it is matched on MAC only.
resource "routeros_ip_dhcp_server_lease" "iot_13" {
  address     = "10.0.40.13"
  mac_address = "20:4E:F6:B0:47:33"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
}

# Printer Static Lease
resource "routeros_ip_dhcp_server_lease" "iot_printer" {
  address     = "10.0.40.10"
  mac_address = "C8:94:02:3C:74:B4"
  client_id   = "1:c8:94:2:3c:74:b4"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "Brother HL-L2350DW printer"
}

# Soundbar Static Lease (added 2026-10-22) — pins the address the casting rule
# in firewall.tf targets. Same address it already held dynamically.
resource "routeros_ip_dhcp_server_lease" "iot_soundbar" {
  address     = "10.0.40.14"
  mac_address = "B8:A0:B8:18:91:F4"
  client_id   = "1:b8:a0:b8:18:91:f4"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "Samsung HW-Q930F soundbar"
}

# LG C6 TV Static Lease — pins the address the TRUSTED access rule in
# firewall.tf targets. Created 2026-11-20 from another checkout and never
# committed. It is adopted here through an import block (imports.tf).
#
# dhcp_option (added 2026-12-12) makes the router the TV's resolver. Glasshouse
# on the TV connects to the MQTT broker by name (TLS checks it), and that
# record exists only in the router's static DNS, written by ExternalDNS. As a
# side effect, all of the TV's lookups now go through NextDNS.
resource "routeros_ip_dhcp_server_lease" "iot_lg_tv" {
  address     = "10.0.40.9"
  mac_address = "8C:77:79:69:64:2E"
  client_id   = "1:8c:77:79:69:64:2e"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "LG C6 TV"
  dhcp_option = routeros_ip_dhcp_server_option.iot_router_dns.name
}

# Samsung washer and dryer Static Leases (added 2026-12-28) — same addresses
# they already held dynamically. Neither sends a client-id, so both are matched
# on MAC only.
resource "routeros_ip_dhcp_server_lease" "iot_dryer" {
  address     = "10.0.40.18"
  mac_address = "68:3A:48:36:5E:DB"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "Samsung dryer"
}

resource "routeros_ip_dhcp_server_lease" "iot_washer" {
  address     = "10.0.40.19"
  mac_address = "50:FD:D5:06:E3:98"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "Samsung washer"
}

# Echo Show Static Lease (added 2026-12-28) — same address it already held
# dynamically.
resource "routeros_ip_dhcp_server_lease" "iot_echo_show" {
  address     = "10.0.40.8"
  mac_address = "D8:BE:65:F9:61:59"
  client_id   = "1:d8:be:65:f9:61:59"
  server      = routeros_ip_dhcp_server.iot_dhcp.name
  comment     = "Echo Show (Aaron's office)"
}
