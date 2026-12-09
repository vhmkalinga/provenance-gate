# DELIBERATELY VULNERABLE. Do not run this anywhere that matters.
#
# The same app on a 2020 base image with known, fixable critical CVEs. The
# pipeline signs and attests it like a real release (with the CVE gate switched
# to report-only) so the demo can show that a valid signature alone does not get
# an image into the cluster: the attested scan result has to pass too.
FROM node:14.0.0-alpine

WORKDIR /app
COPY package.json ./
COPY src ./src
USER node
CMD ["node", "src/server.js"]
