# SRS v7.0-b0 Pre-implementation Verification

## Status

SRS v7.0-b0 is **Under Evaluation - Official Beta Release**. This preflight
verifies image identity, RTMPS configuration parsing, listener startup, and a
TLS handshake only. It does not validate publishing ingestion or any end-to-end
media route.

## Official image identity

- Official repository: `ossrs/srs` on Docker Hub.
- Tag: `v7.0-b0` (active).
- Official GitHub release: https://github.com/ossrs/srs/releases/tag/v7.0-b0
- Release classification: prerelease / Beta 0.
- Release commit: `694e3cc7c25eacbe615efad784003d19e2c31dae`.
- Release and runtime version: `7.0.218`.
- Docker Hub multi-platform index digest:
  `sha256:36c11cac65adac3e392da905d432df6a497e640ad58d177df958bf7e2e96386e`.
- Docker Hub Linux/amd64 image digest:
  `sha256:372f817d21121bc8820ace0a00174502e27bcfa0e8945863a30470179da15640`.
- Pulled platform: `linux/amd64`.
- Immutable candidate reference:
  `ossrs/srs@sha256:36c11cac65adac3e392da905d432df6a497e640ad58d177df958bf7e2e96386e`
  with platform `linux/amd64`.

The tag metadata and platform digest were read from the official Docker Hub
`ossrs/srs` repository. The release API identifies the tag as a prerelease and
contains the release commit and `7.0.218` version. The local Docker image
inspection reported `linux/amd64` and the same index digest.

## Commands and outcomes

### Pull and identify

```powershell
docker pull ossrs/srs:v7.0-b0
docker image inspect ossrs/srs:v7.0-b0 --format '{{.Id}}|{{.Os}}/{{.Architecture}}|{{json .RepoDigests}}'
docker run --rm --entrypoint /usr/local/srs/objs/srs ossrs/srs:v7.0-b0 -v
```

Results:

- Pull succeeded from `docker.io/ossrs/srs`.
- The image reported `linux/amd64` and the verified index digest above.
- Runtime version command returned `7.0.218`.

### Validate RTMPS configuration

The candidate image contains `conf/rtmps.conf`, `conf/server.key`, and
`conf/server.crt`. The supplied RTMPS config enables the dedicated listener on
port 1443. The sample key and certificate were copied to a temporary host
directory, then mounted read-only into the exact image for validation:

```powershell
docker run --rm `
  --mount "type=bind,source=<temp>\server.key,destination=/usr/local/srs/conf/server.key,readonly" `
  --mount "type=bind,source=<temp>\server.crt,destination=/usr/local/srs/conf/server.crt,readonly" `
  --entrypoint /usr/local/srs/objs/srs `
  ossrs/srs:v7.0-b0 -t -c conf/rtmps.conf
```

Result: configuration syntax check succeeded (`config file conf/rtmps.conf
test is successful`).

### Start listener and check TLS

An ephemeral container was started with the same read-only certificate/key
mounts. Its only published host binding was loopback:

```powershell
docker run -d --name mpl-lab4-srs7-rtmps-preflight `
  -p 127.0.0.1:11443:1443 `
  --mount "type=bind,source=<temp>\server.key,destination=/usr/local/srs/conf/server.key,readonly" `
  --mount "type=bind,source=<temp>\server.crt,destination=/usr/local/srs/conf/server.crt,readonly" `
  --entrypoint /usr/local/srs/objs/srs `
  ossrs/srs:v7.0-b0 -c conf/rtmps.conf
```

The container reached `running`; inspection reported both certificate mounts as
read-only. SRS logs included:

```text
RTMP listen at tcp://0.0.0.0:1935
RTMPS listen at tcp://0.0.0.0:1443
```

The RTMPS listener completed a client TLS handshake on the loopback binding:

```powershell
python -c "import socket,ssl; c=ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT); c.check_hostname=False; c.verify_mode=ssl.CERT_NONE; s=c.wrap_socket(socket.create_connection(('127.0.0.1',11443),timeout=5),server_hostname='localhost'); print('TLS handshake:',s.version()); print('cipher:',s.cipher()[0]); s.close()"
```

Result: `TLSv1.2`, cipher `ECDHE-RSA-AES256-GCM-SHA384`.

The certificate was the image's bundled test certificate. It was not trusted
or assessed as a production certificate. The successful TLS handshake does not
prove that an RTMP publish session can ingest media.

## Environment and cleanup

- Docker Engine: `29.9.1`, Linux/amd64.
- Docker Compose: `5.6.0`.
- The existing project baseline previously recorded Engine `29.10.1` and
  Compose `5.8.1`; no host tooling was changed.
- The temporary test container was stopped and removed.
- The temporary certificate/key directory was removed.
- No Compose deployment, persistent SRS service, or network-exposed listener
  remains.
- No RTMP, RTMPS media publishing, WHIP, SRT, relay, HLS, WHEP, player,
  resource, or stability tests were performed in this preflight.

## Next validation boundary

This result supports continuing implementation with SRS v7.0-b0 as an
evaluation candidate. It does not make the beta an approved or production
validated baseline. Protocol ingestion and delivery paths remain unvalidated
until tested with the publisher simulator and canonical media.
