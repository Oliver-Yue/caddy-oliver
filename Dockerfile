# syntax=docker/dockerfile:1

ARG CADDY_BUILDER_IMAGE=caddy:builder
ARG CADDY_IMAGE=caddy:latest

# 阶段一：始终在宿主机原生架构（amd64）上运行官方 builder，用 Go 交叉编译目标架构
FROM --platform=$BUILDPLATFORM ${CADDY_BUILDER_IMAGE} AS builder

# 由 Docker Buildx 自动注入目标平台（linux/amd64 或 linux/arm64）
ARG TARGETOS
ARG TARGETARCH

# 可选锁定插件版本/提交（留空时沿用 caddy-l4 默认最新版与 forwardproxy 的 naive 分支）
ARG CADDY_L4_REF=""
ARG NAIVE_REF="naive"

# CGO_ENABLED=0 生成纯静态 Go 二进制，无需 QEMU 模拟，交叉编译快且稳定
# 官方 caddy:builder 已内置匹配版本的 CADDY_VERSION 与 XCADDY_SETCAP=1
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} xcaddy build \
    --with "github.com/mholt/caddy-l4${CADDY_L4_REF:+@${CADDY_L4_REF}}" \
    --with "github.com/caddyserver/forwardproxy=github.com/klzgrad/forwardproxy@${NAIVE_REF}" \
    --output /usr/bin/caddy

# 阶段二：使用对应目标架构（amd64 / arm64）的官方 Caddy 镜像，仅替换 caddy 二进制
FROM ${CADDY_IMAGE}

COPY --from=builder /usr/bin/caddy /usr/bin/caddy
