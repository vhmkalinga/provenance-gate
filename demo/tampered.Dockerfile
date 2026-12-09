# Simulates an attacker who can push to the registry but cannot sign as the
# release workflow: the signed image plus one extra layer.
ARG SIGNED_IMAGE
FROM ${SIGNED_IMAGE}
COPY payload.js /app/src/payload.js
