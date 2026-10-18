ARG BASE_IMAGE=ghcr.io/linuxserver/openssh-server:latest
FROM ${BASE_IMAGE}

RUN apk add --no-cache borgbackup
