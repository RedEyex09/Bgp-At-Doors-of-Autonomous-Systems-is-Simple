
FROM alpine:3.20

# iproute2  : the modern `ip` command (busybox's own `ip` is cut down)
# iputils   : a full-featured ping
# tcpdump   : so we can prove from the host what reached it
# --no-cache: do not keep the package index -> smaller image

RUN apk add --no-cache iproute2 iputils tcpdump

# Deliberately NOTHING here: no IP, no route, no hostname.
# Addressing belongs to the topology, not the image.
CMD ["/bin/sh"]