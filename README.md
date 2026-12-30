# Paseo + Pi container

This repository builds a child image of the official
[`ghcr.io/getpaseo/paseo:latest`](https://github.com/getpaseo/paseo) image. It
includes the Paseo daemon, Pi coding agent, Git, Python/pip, SSH, ripgrep, curl,
and the custom Pi extensions used by this project. The image also installs the
latest Matt Pocock engineering skills at build time.

The published image is:

```text
ghcr.io/mhoyer-ai/paseo-pi:latest
```

## Included add-ons

- `@earendil-works/pi-coding-agent` installed globally with npm (`latest` by
  default).
- Matt Pocock's `skills` repository, cloned from `main` during the image build.
- `mattpocock-engineering.ts`, which exposes the engineering skills to Pi.
- `minimal-footer.ts`, the custom Pi footer extension.
- Common daily coding tools supplied by the Paseo base and the packages above.

Extensions execute with Pi's permissions. Only use extension sources you trust.
The image does not mount the host Docker socket or the host's `~/.pi/agent`.

The add-ons are stored under `/opt/paseo-pi` in the image. On startup, the
entrypoint copies missing extensions and skills into the persistent Pi home, so
Compose bind mounts do not hide them. Existing user files are not overwritten.

## Build locally

```bash
docker build -t paseo-pi:local .
```

To use a different upstream or add-on revision, override the build arguments:

```bash
docker build \
  --build-arg PASEO_IMAGE=ghcr.io/getpaseo/paseo:latest \
  --build-arg PI_VERSION=latest \
  --build-arg MATTPOCOCK_SKILLS_REF=main \
  -t paseo-pi:local .
```

## Run with Compose

Copy the environment template and choose a strong Paseo password and the model
ID exposed by your inference server:

```bash
cp .env.example .env
# Edit .env before starting the container.
docker compose up -d
```

The Compose file starts the Paseo daemon and web UI on port `6767`. Open
<http://localhost:6767>. The persistent `./paseo-home` directory contains Paseo
state, Pi settings, sessions, and any credentials; `./workspace` is the code
folder available to agents.

For a local development build, set `PASEO_PI_IMAGE=paseo-pi:local` in `.env` (or
pass `PASEO_PI_IMAGE=paseo-pi:local` to `docker compose`). Then run:

```bash
docker compose up -d --force-recreate
```

### Start Pi directly

The image retains Paseo's entrypoint, so a command is executed as the `paseo`
user after the same environment and volume setup:

```bash
docker compose run --rm -it paseo pi
```

You can also start an agent from the Paseo web UI by selecting the Pi provider.
The `pi` executable is available on `PATH` inside the container.

## Connect a self-hosted inference engine

Pi needs an OpenAI-compatible chat-completions endpoint. The usual endpoint is
`<INFERENCE_HOST>/v1`; if `INFERENCE_HOST` already ends in `/v1`, the entrypoint
does not add it twice.

Set these values in `.env`:

```dotenv
INFERENCE_HOST=http://host.docker.internal:8000
INFERENCE_API_KEY=local
INFERENCE_MODEL=your-exact-model-id
```

- `INFERENCE_HOST` is the scheme, host, and optional port of the inference
  server. Use a remote URL when the server is not on the Docker host.
- `INFERENCE_API_KEY` is the API key expected by the server. Use `local` or any
  non-empty placeholder for servers that do not require authentication.
- `INFERENCE_MODEL` must exactly match a model ID returned by the server's
  `/v1/models` endpoint.

On the first container start, the entrypoint creates
`paseo-home/.pi/agent/models.json` with a `self-hosted` provider. It stores
`$INFERENCE_API_KEY` as an environment reference rather than writing the secret
into the file. An existing `models.json` is never overwritten. After changing
the inference settings, edit that file or move it aside and restart to generate
a new one.

For an inference server running on the Docker host, Compose maps
`host.docker.internal` to the host gateway. If the server is another Compose
service, use its service name and network instead, for example
`INFERENCE_HOST=http://inference:8000`.

Check the endpoint from inside the container:

```bash
docker compose exec paseo curl -fsS http://host.docker.internal:8000/v1/models
```

Then verify that Pi can see the configured model:

```bash
docker compose run --rm paseo pi --list-models
```

If your server has different capabilities, edit the generated model's
`contextWindow`, `maxTokens`, `reasoning`, or `input` metadata in the persistent
`models.json` file.

## Releases

`.github/workflows/docker.yml` builds and publishes multi-architecture images
(`linux/amd64` and `linux/arm64`) to GHCR:

- on every push to `main`;
- on `v*` tags, adding the tag as an image tag;
- daily at 03:17 UTC;
- through manual workflow dispatch.

Each publishing build publishes `latest`, a 12-character commit SHA tag, and
the pure `<paseo-version>` tag (for example, `0.23.2`). The workflow reads
`paseo --version` from the upstream image and pins `PASEO_IMAGE` to that exact
version, so the pure version tag identifies the Paseo version in the image.
Subsequent builds update that version tag even when the upstream version stays
the same and only the resulting image SHA changes. For `v*` source tags, it also
publishes the source tag itself.

For example, `ghcr.io/mhoyer-ai/paseo-pi:0.23.2` identifies Paseo `0.23.2`.
You can verify the version in a pulled image:

```bash
docker run --rm ghcr.io/mhoyer-ai/paseo-pi:0.23.2 paseo --version
```

Pull request builds validate the image without publishing it. The workflow still
pulls the latest Pi npm package and Matt Pocock skills branch, so scheduled builds
pick up upstream changes.

To publish a version manually, create and push a `vX.Y.Z` tag. GHCR authentication
uses the workflow's `GITHUB_TOKEN` with `packages: write` permission.
