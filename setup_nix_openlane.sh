#!/usr/bin/env bash
set -euo pipefail

cat > /etc/nix/nix.conf <<'EOF'
sandbox = true
experimental-features = nix-command flakes
trusted-users = root burguete
extra-substituters = https://openlane.cachix.org
extra-trusted-public-keys = openlane.cachix.org-1:qqdwh+QMNGmZAuyeQJTH9ErW57OWSvdtuwfBKdS254E=
EOF

systemctl restart nix-daemon
echo "=== /etc/nix/nix.conf actualizado ==="
cat /etc/nix/nix.conf
