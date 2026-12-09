FROM gcr.io/distroless/nodejs22-debian13:nonroot@sha256:df9874dc88ade797f8d64afe03815591fc71eb3d8d4a86bf2bda04275b21dab1

ARG GIT_SHA=unknown
ARG APP_VERSION=dev
LABEL org.opencontainers.image.source="https://github.com/vhmkalinga/provenance-gate" \
      org.opencontainers.image.revision="${GIT_SHA}"

WORKDIR /app
COPY package.json ./
COPY src ./src

ENV NODE_ENV=production GIT_SHA=${GIT_SHA} APP_VERSION=${APP_VERSION}
USER 65532:65532
EXPOSE 8080
CMD ["src/server.js"]
