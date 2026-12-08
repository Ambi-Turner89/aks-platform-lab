# Multi-stage: compile in a full image, ship a static binary on distroless (no shell, no package manager,
# tiny CVE surface, runs as non-root UID 65532).
# PROD: pin by digest; Dependabot proposes bumps.
FROM golang:1-alpine AS build
WORKDIR /src
COPY go.mod main.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/demo-api .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/demo-api /demo-api
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/demo-api"]
