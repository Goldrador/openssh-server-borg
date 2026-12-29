# openssh-server-borg

OpenSSH Server with integrated BorgBackup, based on
[`linuxserver/openssh-server`](https://github.com/linuxserver/docker-openssh-server).
The published image supports `linux/amd64`.

## Optional Borg-only mode

Set these variables on a dedicated backup container and mount your repository
directory read-write at `/backup`:

```yaml
environment:
  BORG_ONLY: "true"
  BORG_RESTRICT_PATH: /backup
  SUDO_ACCESS: "false"
```

With `BORG_ONLY` unset or `false`, the original SSH service runs unchanged.
With `true`, all authorized keys use public-key authentication and run
`borg serve --restrict-to-path`. Shell commands, SFTP, PTYs, user SSH startup
scripts and forwarding are disabled. Clients can still restore, prune and
compact. Every authorized key has the same access to all repositories under
the selected directory. Use a dedicated container for each trust boundary.

`BORG_RESTRICT_PATH` defaults to `/backup`. Subdirectories must already exist
and use only letters, digits, underscores, dots and hyphens in each component.
Invalid mode values, missing directories, symlinks and traversal prevent the
SSH service from starting. Keep paths stable across upgrades.

LinuxServer still initializes the user, host keys and authorized keys. Keep
`/config` writable and protect it from untrusted changes. Restrictions are
passed to sshd at startup and never written into the persisted sshd_config.
Check existing custom SSH settings and keys before switching modes. Disabling
Borg-only mode restores normal SSH access for those keys. Network policy
remains a separate deployment concern.

After building locally, run `bash tests/borg-only.sh openssh-server-borg`
to test the opt-in mode and compare the default sshd configuration with
upstream. The test uses disposable keys and storage in a container with
only loopback networking.

## Image tags

- `ghcr.io/goldrador/openssh-server-borg:latest`
- `ghcr.io/goldrador/openssh-server-borg:<upstream-version>-borg<revision>`

The upstream version comes from LinuxServer's `build_version` label, including
its LinuxServer build revision. `BORG_REVISION` contains our own positive integer
revision, initially `1`. For example, an upstream version `10.0_p1-r0-ls1`
would produce `10.0_p1-r0-ls1-borg1` (illustrative version only).

Increase `BORG_REVISION` when changing the Borg extension, including when you
want to publish newer Borg packages without an upstream image update.
This revision is independent of the installed BorgBackup package version.

## Automated builds

A single workflow runs daily at **04:00 UTC**, on relevant pushes to `main`,
and manually through **Actions → Build docker image → Run workflow**.
Publishing is restricted to the repository's default branch.

The workflow resolves upstream `latest` to an immutable digest first, reads
its version, then builds from that exact digest. Both output tags therefore
refer to an image built from the base whose version was read.
The inherited `build_version` label still describes the LinuxServer base;
`org.opencontainers.image.version` describes this image's combined version.

Scheduled runs skip the build when the published `latest` has the same base
digest and combined version. Existing images without the new labels trigger
a migration build. Pushes and manual runs always build. Repeated builds of the
same version overwrite its tag; Alpine package repositories can change between
builds. Use the published image's digest when an exact image is required.

The workflow uses the built-in `GITHUB_TOKEN` with `packages: write` to publish
to GHCR. An existing GHCR package must grant this repository Actions write access.
No additional registry secret is required.

## Inspect versions

```bash
docker pull ghcr.io/goldrador/openssh-server-borg:latest
docker image inspect ghcr.io/goldrador/openssh-server-borg:latest \
  --format '{{ index .Config.Labels "org.opencontainers.image.version" }}'
docker run --rm --entrypoint borg \
  ghcr.io/goldrador/openssh-server-borg:latest --version
```

## Local build

```bash
docker build -t openssh-server-borg .
```

Local builds default to the upstream `latest`. To select an exact base, pass
`--build-arg BASE_IMAGE=ghcr.io/linuxserver/openssh-server@sha256:...`.
The combined version labels and registry tags are assigned by the workflow.
