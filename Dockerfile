FROM --platform=$BUILDPLATFORM golang:1.26.12 as go
ARG TARGETOS=linux
ARG TARGETARCH
ENV GOOS=${TARGETOS} GOARCH=${TARGETARCH}
ENV GO111MODULE=on
ENV CGO_ENABLED=0
RUN go install github.com/go-delve/delve/cmd/dlv@v1.28.0 && cp "$(find "$(go env GOPATH)/bin" -name dlv -type f)" /bin/
RUN go install github.com/grpc-ecosystem/grpc-health-probe@v0.4.65 && cp "$(find "$(go env GOPATH)/bin" -name grpc-health-probe -type f)" /bin/
ADD https://github.com/spiffe/spire/releases/download/v1.2.2/spire-1.2.2-linux-x86_64-glibc.tar.gz .
RUN tar xzvf spire-1.2.2-linux-x86_64-glibc.tar.gz -C /bin --strip=2 spire-1.2.2/bin/spire-server spire-1.2.2/bin/spire-agent


FROM go as build
WORKDIR /build
COPY go.mod go.sum ./
COPY ./local ./local
COPY ./internal/imports ./internal/imports
RUN go build ./internal/imports
COPY . .
RUN go build -mod=vendor -o /bin/nsmgr .

FROM build as test
CMD go test -test.v ./...

FROM test as debug
CMD dlv -l :40000 --headless=true --api-version=2 test -test.v ./...

FROM alpine:3.24 as runtime
RUN apk upgrade --no-cache
COPY --from=build /bin/nsmgr /bin/nsmgr
COPY --from=build /bin/dlv /bin/dlv
COPY --from=build /bin/grpc-health-probe /bin/grpc-health-probe
ENTRYPOINT ["/bin/nsmgr"]
