# Build the Next.js frontend once; no Node process is needed at runtime.
FROM --platform=$BUILDPLATFORM node:24.24.0-alpine@sha256:deb5d6677935319519001805859a80efb24b45a7e9e291f574809f3b938eba6f AS web
WORKDIR /web
ENV NEXT_TELEMETRY_DISABLED=1
COPY web/package.json web/package-lock.json ./
RUN npm ci --no-fund
COPY web/ ./
RUN npm run build

# Must be >= the `go` directive in go.mod — this image sets GOTOOLCHAIN=local,
# so an older builder hard-fails with "go.mod requires go >= X". Bump in
# lockstep with any go.mod bump.
FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine3.24@sha256:73ccbb50bd7aee45389a12248d61e76f144a841429551fd6208201b535b09868 AS builder

WORKDIR /src

COPY go.mod go.sum ./
RUN go mod download
COPY cmd ./cmd
COPY internal ./internal

ARG TARGETOS
ARG TARGETARCH

RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -ldflags="-s -w" -o /out/hello-kupe ./cmd/hello-kupe

# Runtime stage: distroless, in the variant with a busybox shell, so a terminal
# can be opened in the app from the Kupe console.
FROM gcr.io/distroless/static:debug-nonroot@sha256:3e7f48d714a3298b4df1a69fbc8809dd6fadd16c306838862fffc2895b168158

WORKDIR /

COPY --from=builder /out/hello-kupe /hello-kupe
COPY --from=web /web/out /web
ENV WEB_ROOT=/web

EXPOSE 8080

ENTRYPOINT ["/hello-kupe"]
