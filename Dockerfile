FROM gcr.io/distroless/nodejs22-debian13:nonroot@sha256:39c66687298417dbf3ff2fb8b6012c20554494e16414ef7afd07b9abbb45b501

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
