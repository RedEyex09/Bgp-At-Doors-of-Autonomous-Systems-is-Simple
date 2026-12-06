
FROM debian:bookworm-slim

# One RUN layer: add FRR's repository, install everything, clean up.
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl gnupg ca-certificates \
 # FRR's signing key and repository (bookworm = Debian 12)
 && curl -fsSL https://deb.frrouting.org/frr/keys.gpg \
      -o /usr/share/keyrings/frrouting.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/frrouting.gpg] \
https://deb.frrouting.org/frr bookworm frr-stable" \
      > /etc/apt/sources.list.d/frr.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      frr frr-pythontools \
      # iproute2    : ip link add ... type vxlan        -> Part 2 and 3
      # bridge-utils: brctl showmacs br0, as the subject shows
      # tcpdump     : capture VXLAN traffic from the router itself
      # busybox     : subject requirement, plus a useful toolbox
      iproute2 bridge-utils tcpdump iputils-ping busybox \
 && apt-get purge -y curl gnupg \
 && apt-get autoremove -y \
 && rm -rf /var/lib/apt/lists/*

# Enable BGPD, OSPFD and the IS-IS engine.
COPY daemons /etc/frr/daemons
COPY docker-start /usr/lib/frr/docker-start
RUN chmod +x /usr/lib/frr/docker-start \
 && chown frr:frr /etc/frr/daemons

# CRITICAL for GNS3: a declared volume is stored in the project folder,
# so `write memory` survives closing and reopening the project.
VOLUME ["/etc/frr"]

CMD ["/bin/sh", "-c", "/usr/lib/frr/docker-start & exec /bin/sh"]