#!/usr/bin/env bash
# Apply zydou's telemt fixes on top of upstream main.
#
# Upstream telemt/telemt is built nightly. These patches carry two fixes that
# are not (yet) merged upstream, re-based onto current main:
#
# 1. writer-seq-close.patch — on an iOS multi-account switch the client does a
#    hard TCP reconnect while the middle-proxy kept the upstream writer idle.
#    Rebinding to that writer reused an advanced seq_no/IV against a session the
#    server had already closed ("ME RPC seq mismatch"). When the disconnected
#    writer has no other bound clients, close it so the refill creates a fresh
#    writer with seq_no starting at 0.
#
# 2. ip-sni-raw-only.patch — rustls maps an IP tls_domain to
#    ServerName::IpAddress, which omits the SNI extension, so the rustls cert
#    fetch fails for IP front servers that require SNI. For an IP SNI we skip
#    the rustls path and keep the raw probe result, which already sends the
#    literal IP in SNI. This is a minimal re-work of the original fix (which
#    also parsed the cert chain out of the raw handshake records); the raw path
#    already yields the behavior profile, and cert_payload is optional, so
#    leaving it unset keeps the patch small and drift-resistant.
set -euo pipefail

if ! git apply --check ../telemt/writer-seq-close.patch; then
  echo "::error::telemt/writer-seq-close.patch does not apply — upstream src/transport/middle_proxy/{registry/writer.rs,send/close.rs} drifted. Re-generate the patch or drop it."
  exit 1
fi
git apply ../telemt/writer-seq-close.patch

if ! git apply --check ../telemt/ip-sni-raw-only.patch; then
  echo "::error::telemt/ip-sni-raw-only.patch does not apply — upstream src/tls_front/fetcher/{strategy.rs,tests.rs} drifted. Re-generate the patch or drop it."
  exit 1
fi
git apply ../telemt/ip-sni-raw-only.patch
