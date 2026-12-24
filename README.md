# PHP-FPM Docker image

An Alpine-based PHP-FPM image with Composer and configurable extensions. Built from the
[official PHP image](https://hub.docker.com/_/php) for `linux/amd64` and
`linux/arm64`. Supported PHP minor versions are 8.2, 8.3, 8.4, 8.5 and 8.6.

Unsupported PHP 7.4.33, 8.0.30 and 8.1.34 are available for migration testing
only. These releases no longer receive upstream security fixes. Avoid using
them in production.

The image is not yet released; the published tags below describe the intended
workflow output.

## Getting started

Install [Docker](https://docs.docker.com/get-docker/), then
build and inspect an image on the local machine:

```sh
sh build.sh 8.5
docker run --rm local/php:8.5 php -v
docker run --rm local/php:8.5 php -m
docker run --rm local/php:8.5 composer --version
```

The default command runs PHP-FPM on port `9000`, with `/var/www/html` as the
working directory. PHP-FPM uses FastCGI rather than HTTP. Put a web server such as
NGINX in front of it and do not expose the FPM port directly to the internet.

### Docker Compose

After building `local/php:8.5`, a PHP service can be configured as follows:

```yaml
services:
  php:
    image: local/php:8.5
    working_dir: /var/www/html
    environment:
      PHP_ENABLED_EXTENSIONS: "apcu gd gmp intl pdo_mysql pdo_pgsql redis sodium xdebug"
      PHP_MEMORY_LIMIT: 256M
      PHP_UPLOAD_MAX_FILESIZE: 32M
    volumes:
      - .:/var/www/html
```

Connect a web server on the same network to `php:9000`. The web server
and PHP container must use matching file paths for application files.

## Configuration

PHP-FPM and CLI commands run with `docker compose exec` use the same
`php.ini-production` and startup-generated configuration. An unavailable or
unloadable requested extension causes startup to fail.

| Variable | Description |
| --- | --- |
| `PHP_ENABLED_EXTENSIONS` | Space-separated list replacing the default extension list; unset or empty uses the defaults |
| `PHP_MEMORY_LIMIT` | PHP `memory_limit`, for example `256M` |
| `PHP_SHORT_OPEN_TAG` | PHP `short_open_tag`, for example `On` |
| `PHP_UPLOAD_MAX_FILESIZE` | PHP `upload_max_filesize`, for example `32M` |
| `PHP_MAX_EXECUTION_TIME` | PHP `max_execution_time` in seconds |
| `PHP_MAX_INPUT_TIME` | PHP `max_input_time` in seconds |
| `PHP_MAX_INPUT_VARS` | PHP `max_input_vars` |
| `PHP_DISPLAY_ERRORS` | PHP `display_errors`, for example `Off` |
| `PHP_POST_MAX_SIZE` | PHP `post_max_size`, for example `32M` |
| `PHP_ALLOW_URL_FOPEN` | PHP `allow_url_fopen`, for example `On` |
| `PHP_DISPLAY_STARTUP_ERRORS` | PHP `display_startup_errors`, for example `Off` |
| `PM_MAX_CHILDREN` | Positive integer for the FPM pool's `pm.max_children` when starting `php-fpm` |

Values are validated before being written to configuration. For example:

```sh
docker run --rm \
  -e "PHP_ENABLED_EXTENSIONS=apcu gd gmp intl pdo_mysql pdo_pgsql redis sodium xdebug" \
  local/php:8.5 php -m
```

### Extensions

By default, the image enables `apcu`, `gd`, `gmp`, `intl`, `opcache`,
`pdo_mysql`, `pdo_pgsql`, `redis`, and `sodium`.

Additional installed extensions include `amqp`, `bcmath`, `exif`, `ldap`,
`memcached`, `mongodb`, `mysqli`, `soap`, `sockets`, `xdebug`, `yaml`, and `zip`. PHP
also provides built-in extensions. Use `PHP_ENABLED_EXTENSIONS` to select
installed extensions explicitly. Built-in extensions cannot be unloaded.
On PHP 8.5 and newer, OPcache is built in: omitting it from the list sets
`opcache.enable=0` instead.

When OPcache is enabled, `opcache.validate_timestamps` is off; restart PHP-FPM
after deploying changed PHP files. Selecting Xdebug enables debug mode and
starts debugging with each request by default.

Custom files mounted in `/usr/local/etc/php/conf.d` are retained. The entrypoint
does not remove extensions loaded by those files. If you override
`PHP_INI_SCAN_DIR`, keep `/tmp/php-image-config` in the scan path.

### Alpine and non-root use

Alpine uses musl rather than glibc and provides BusyBox shell utilities. Check
that native binaries and scripts are compatible. Alpine's `www-data` user has
UID and GID `82`, which may affect access to bind-mounted files. Non-root
startup requires a writable `/tmp` for generated configuration. For a read-only
root filesystem, mount a separate tmpfs at `/tmp` for each PHP container.

## Tags

After publication, the intended tags for each supported PHP version are:

- Minor version: `X.Y`
- Full PHP release: `X.Y.Z`
- `latest`: the latest successful build of the newest supported PHP version
  (currently `8.6`)

Tags are mutable. For reproducible deployments, use a published
manifest digest:

```text
luxurydab/php@sha256:<published-manifest-digest>
```

CI publishes through the final day of [PHP security support](https://www.php.net/supported-versions.php) for each branch. Existing tags remain pullable but receive no further updates.

## Building and testing

Select any version from `versions.env`:

```sh
sh build.sh 8.6
sh tests/smoke.sh local/php:8.6 8.6
```

Pass an optional second argument to `build.sh` to choose another image tag.
Local builds use the host's default platform; the multi-architecture images are
assembled by CI.

The smoke tests exercise extension loading, runtime settings, non-root startup,
Composer, PHP-FPM and an NGINX-to-FPM request. They require a running Docker
daemon and use an NGINX Alpine image.

Supported PHP base images use floating minor-version tags, so each build pulls the latest
available upstream patch release and the Alpine version provided by the official
PHP image. The Composer 2 image also floats. Each PECL extension is pinned by
version and SHA-256 in `versions.env`. The build verifies the downloaded archive
before extraction. When updating a version, cross-check the exact PECL archive
against a publisher release or independent distribution checksum and update
both pins together. The initial pins were checked against FreeBSD Ports
`distinfo` (Redis, APCu, AMQP, YAML, Memcached), the MongoDB driver's GitHub
release asset digest, and the matching archive from xdebug.org.

Legacy builds use exact PHP patch tags. Select the minor version locally
(for example, `sh build.sh 7.4`). PHP 7.4 and 8.0 use MongoDB 1.20.1;
PHP 8.1 uses MongoDB 2.4.1. PHP 7.4 uses Xdebug 3.1.6.

PHP 8.6 uses Xdebug 3.6.0alpha1 directly from xdebug.org, pinned to the
publisher's SHA-256, because Xdebug 3.5 does not support PHP 8.6. The 8.6
build also restores the removed `zval_dtor` and `XtOffsetOf` aliases when
compiling YAML 2.3.0 and Memcached 3.4.0, and adapts Memcached's session
handler to the new `zend_string` save path.

Before compiling extensions, each build upgrades installed packages, including
BusyBox, to the latest versions available for the base image's Alpine release.
Both `build.sh` and CI bypass Docker's build cache so the upgrade always runs.

## CI and publishing

GitHub Actions builds and tests each version on native AMD64 and ARM64
runners. Pull requests build and test without registry credentials; a new
revision supersedes only that PR's tests, not another PR or release. Default
branch pushes, scheduled runs, and manual dispatches can publish after both
platforms pass. Before promotion, the workflow checks that the PHP and Alpine
releases match across both tested platform images.

On pushes to `main` and hourly scheduled runs, CI compares each published PHP
minor tag's OCI index annotations (`org.opencontainers.image.revision` and
`org.opencontainers.image.base.digest`) with the Git commit and current PHP
base image digest. It skips the build only when both match. Missing tags or
annotations trigger a build. Both architectures use the same pinned base digest.

PHP 7.4, 8.0 and 8.1 are excluded from pull requests, pushes, schedules and
**All**. To publish a legacy image once, use **Run workflow** on `main` and
select that specific PHP version. Selecting it again explicitly rebuilds it.

Use **Run workflow** with **All** or a single PHP version to force a rebuild
without checking published tags. This also picks up Composer or Alpine package
updates when neither the PHP base nor the repository has changed. Each branch's
publication cutoff still applies.

For each version, the workflow pushes tested platform images to staging tags,
checks the combined multi-architecture manifest, then promotes version tags.
The highest PHP version in `versions.env` also receives `latest`.
The build summary shows Trivy results for each PHP version and architecture.
The workflow uploads full vulnerability reports and SBOMs as artifacts and
publishes per-platform provenance. Findings do not fail the build.
Publishing requires a `DOCKERHUB_USERNAME` variable and a
`DOCKERHUB_TOKEN` secret. Configure the token as a repository secret or a
`production` environment secret; an environment secret takes precedence.
Configure environment protection rules in GitHub if approval is required.

To scan a local image independently, install [Trivy](https://aquasecurity.github.io/trivy/)
and run:

```sh
trivy image local/php:8.5
```

## Contributing

Issues and pull requests are welcome. For changes to image behavior, build and
run the smoke tests for the affected PHP versions and describe the validation
performed in the pull request.

### Check staged changes for secrets

Install the [Betterleaks CLI](https://github.com/betterleaks/betterleaks#installation)
(v2; `brew install betterleaks` on macOS). From the repository root,
enable the pre-commit hook once per clone:

```sh
git config --local core.hooksPath .githooks
```

If you already use custom Git hooks, call [the pre-commit hook](.githooks/pre-commit)
from your existing hook instead of replacing your hooks path.
Run `.githooks/pre-commit` for the same check manually after `git add`.
It scans staged changes without contacting credential providers, redacts detected secrets, and blocks the
commit if it finds a potential leak or cannot run the scan. Remove any
secret from the staged changes and re-stage the fix before retrying.

## License

[MIT](LICENSE)

The [Docker Hub description](README-DOCKERHUB.md) is maintained separately.
