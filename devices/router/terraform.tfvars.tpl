# Rendered at run time by the mise template task (op inject) and streamed to
# tofu as -var-file=<(...); the resolved values are never written to disk.
# Secrets live in the 1Password "infrastructure" vault.

username       = "terraform"
password       = "op://infrastructure/mikrotik-router/TERRAFORM_PASSWORD"
insecure       = true
pppoe_password = "op://infrastructure/mikrotik-router/PPPOE_PASSWORD"
wg_vps_psk     = "op://infrastructure/wireguard-vps/PSK"
