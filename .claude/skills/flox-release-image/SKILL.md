---
name: flox-release-image
description: Use when a new Flox CLI release is out (or the user says "update to flox X", "bump flox", "new flox version", "rebuild the devcontainer image") and the jbayer/devcontainer-flox image, Dockerfile, and pinned devcontainer.json digest in this repo need to move to it.
---

# Release a new devcontainer image for a Flox release

Moves this repo from the Flox version baked into `docker/Dockerfile` to a newer
stable release, publishes `jbayer/devcontainer-flox:<version>`, and pins the
example devcontainer to the new image digest. One release = one commit titled
`update to flox <version>`.

## Files that carry the version

| File | What to change |
| --- | --- |
| `docker/Dockerfile` | `.deb` URL: `.../stable/deb/flox-<version>.aarch64-linux.deb` |
| `README.md` | `docker buildx build -t jbayer/devcontainer-flox:<version> ...` in *Building the image* |
| `example/.devcontainer/devcontainer.json` | `"image": "jbayer/devcontainer-flox:<version>@sha256:<digest>"` |

`grep -rn '<old-version>' docker README.md example/.devcontainer` must come back
empty when you are done.

## Steps

1. **Find the versions.**
   ```sh
   NEW=$(curl -s https://downloads.flox.dev/by-env/stable/LATEST_VERSION)
   OLD=$(grep -o 'flox-[0-9.]*\.aarch64-linux\.deb' docker/Dockerfile | sed 's/flox-//; s/\.aarch64.*//')
   echo "$OLD -> $NEW"
   curl -sfI "https://downloads.flox.dev/by-env/stable/deb/flox-$NEW.aarch64-linux.deb" >/dev/null && echo deb ok
   ```
   Stop if `NEW` equals `OLD`, or if the `.deb` is not there. Use only stable
   releases. Release candidates (`-rc`) are not published to the stable channel.

2. **Read the release notes for every version between OLD and NEW**, not only
   the newest: `gh release view v$NEW -R flox/flox`. Look for changes that hit
   the image's own setup and report them to the user before building:
   - the `.deb` or Nix setup: `nix.conf`, `nixbld` users, the daemon, `/nix` ownership
   - `/etc/flox.toml` and config keys: `trusted_environments`, `hide_default_prompt`, `auto_activate*`
   - shell hook and auto-activation changes, which affect `docker/flox-autoactivate.sh`
   - the manifest `schema-version`, if the example env needs a newer CLI

3. **Edit the three files** in the table above. Leave the digest for step 6.

4. **Upgrade both Flox environments.** Both are FloxHub-managed
   (`jbayer/devcontainers` at the root, `jbayer/example` in `example/`):
   ```sh
   flox upgrade --dry-run && flox upgrade
   (cd example && flox upgrade --dry-run && flox upgrade)
   ```
   Each upgrade leaves `local_rev` set in `.flox/env.lock`. **Ask the user
   before running `flox push`** (it publishes to FloxHub). Run it from the root
   and from `example/`. Afterwards, `local_rev` must be `null`. Never commit an
   `env.lock` with a non-null `local_rev`, because other machines fail with
   "refers to a version of the environment that does not exist locally". If
   `push` reports no changes but `local_rev` is still set, copy `local_rev`
   into `rev` and set `local_rev` to `null`.

5. **Build and publish the image.** A Docker daemon is required: check with
   `docker info`, and if it fails, ask the user to start Docker Desktop. The
   image is arm64-only, because the Dockerfile hardcodes the aarch64 `.deb`.
   ```sh
   docker buildx build -t jbayer/devcontainer-flox:$NEW -t jbayer/devcontainer-flox:latest docker/
   docker run --rm jbayer/devcontainer-flox:$NEW flox --version   # must print $NEW
   ```
   **Ask the user before** `docker push --all-tags jbayer/devcontainer-flox`
   (it publishes to Docker Hub).

6. **Pin the digest.** This needs no daemon and reads the registry:
   ```sh
   docker buildx imagetools inspect jbayer/devcontainer-flox:$NEW --format '{{.Manifest.Digest}}'
   ```
   Put it in `devcontainer.json` as `jbayer/devcontainer-flox:$NEW@sha256:...`.
   Use the registry's digest, not a local image ID.

7. **Smoke test** the real devcontainer:
   ```sh
   devcontainer up --workspace-folder example --remove-existing-container
   devcontainer exec --workspace-folder example flox --version            # $NEW
   devcontainer exec --workspace-folder example flox activate -- hello    # Hello, world!
   ```
   Shell auto-activation only runs when the first prompt is drawn, so
   `bash -ic '...'` does not exercise it. Ask the user to open an interactive
   shell (`devcontainer exec --workspace-folder example bash`) and confirm the
   `flox [example]` prompt appears with no trust or auto-activate question.
   The `/nix` and `/home/flox` volumes survive the rebuild, so a pass also
   means existing users upgrade cleanly.

8. **Commit** `update to flox $NEW`. Include the Dockerfile, README,
   devcontainer.json, and any `env.lock`/`manifest.lock` changes (with
   `local_rev: null`). Push only if the user asks.

## Common mistakes

- Updating the Dockerfile but not the README build tag, or not the digest pin.
- Committing `env.lock` with `local_rev` set, before `flox push`.
- Pinning the digest of an image you built but did not push. It doesn't
  resolve for anyone else.
- Pushing the image, or the FloxHub environments, without asking first.
- Reading only the newest release notes when you are skipping several releases.
