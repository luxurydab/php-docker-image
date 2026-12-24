# PHP-FPM

An Alpine-based [PHP-FPM](https://www.php.net/manual/en/install.fpm.php)
image built from the [official PHP image](https://hub.docker.com/_/php).
It includes [Composer](https://getcomposer.org/) and configurable PHP extensions.

**Architectures:** `linux/amd64`, `linux/arm64`

**Source and build instructions:**
[github.com/luxurydab/php-docker-image](https://github.com/luxurydab/php-docker-image)

## Tags

PHP versions `8.2`, `8.3`, `8.4`, `8.5`, and `8.6` are available with these tag
formats:

- `X.Y` and `X.Y.Z`, for example `8.5` and a specific PHP 8.5 patch release
- `latest`, the latest successful build of the newest PHP version

Unsupported legacy tags `7.4` (`7.4.33`), `8.0` (`8.0.30`) and `8.1` (`8.1.34`)
are built only on explicit request, never on a schedule. These PHP releases
no longer receive upstream security fixes. Use them only for migration testing,
not production.

Supported builds use the current official Alpine-based PHP image for each minor version.
Each build upgrades installed packages, including BusyBox, to the latest
versions available for that Alpine release.
The `X.Y.Z` tags reflect the PHP release in the official PHP images.

Tags are archived after [PHP security support](https://www.php.net/supported-versions.php). Archived tags remain
pullable but receive no further updates.

Tags are mutable. For a reproducible deployment, pin a published manifest
digest:

```text
luxurydab/php@sha256:<published-manifest-digest>
```

## Usage

Use a version tag to inspect the image:

```sh
docker run --rm luxurydab/php:8.5 php -v
docker run --rm luxurydab/php:8.5 php -m
docker run --rm luxurydab/php:8.5 composer --version
```

The default command runs PHP-FPM on port `9000`, with `/var/www/html` as the
working directory. PHP-FPM uses FastCGI rather than HTTP. Put a web server such as
NGINX in front of it and do not expose the FPM port directly to the internet.

### Docker Compose

```yaml
services:
  php:
    image: luxurydab/php:8.5
    working_dir: /var/www/html
    environment:
      PHP_MEMORY_LIMIT: 256M
      PHP_POST_MAX_SIZE: 32M
      PHP_UPLOAD_MAX_FILESIZE: 32M
    volumes:
      - .:/var/www/html
```

Connect a web server on the same network to `php:9000`. Application
files must be available at matching file paths in both containers.

### Custom image

```dockerfile
FROM luxurydab/php:8.5
COPY . /var/www/html
WORKDIR /var/www/html
```

## Extensions

By default, the image enables:

`apcu`, `gd`, `gmp`, `intl`, `opcache`, `pdo_mysql`, `pdo_pgsql`, `redis`,
and `sodium`.

Additional installed extensions are `amqp`, `bcmath`, `exif`, `ldap`,
`memcached`, `mongodb`, `mysqli`, `soap`, `sockets`, `xdebug`, `yaml`, and `zip`. PHP
also provides built-in extensions, including PDO. Run `php -m` in the image to
see the extensions enabled for a given configuration.

PHP 8.6 uses Xdebug 3.6.0alpha1, PHP 7.4 uses Xdebug 3.1.6 and PHP 8.0
through 8.5 use Xdebug 3.5. PHP 7.4 and 8.0 use MongoDB 1.20.1; PHP 8.1
uses MongoDB 2.4.1.

Set `PHP_ENABLED_EXTENSIONS` to replace the default list with space-separated
extension names:

```sh
docker run --rm \
  -e "PHP_ENABLED_EXTENSIONS=apcu gd gmp intl pdo_mysql pdo_pgsql redis sodium xdebug" \
  luxurydab/php:8.5 php -m
```

An unavailable requested extension causes startup to fail. Built-in extensions
cannot be unloaded. On PHP 8.5 and newer, built-in OPcache remains loaded, but
`opcache.enable` is turned off when it is absent from the selected list.
When OPcache is enabled, `opcache.validate_timestamps` is off; restart PHP-FPM
after deploying changed PHP files.

## Environment variables

| Variable | Description | Example |
| --- | --- | --- |
| `PHP_ENABLED_EXTENSIONS` | Replace the default extension list | `apcu redis pdo_mysql` |
| `PHP_MEMORY_LIMIT` | PHP `memory_limit` | `256M` |
| `PHP_SHORT_OPEN_TAG` | PHP `short_open_tag` | `On` |
| `PHP_UPLOAD_MAX_FILESIZE` | PHP `upload_max_filesize` | `32M` |
| `PHP_MAX_EXECUTION_TIME` | PHP `max_execution_time` in seconds | `60` |
| `PHP_MAX_INPUT_TIME` | PHP `max_input_time` in seconds | `60` |
| `PHP_MAX_INPUT_VARS` | PHP `max_input_vars` | `1000` |
| `PHP_DISPLAY_ERRORS` | PHP `display_errors` | `Off` |
| `PHP_POST_MAX_SIZE` | PHP `post_max_size` | `32M` |
| `PHP_ALLOW_URL_FOPEN` | PHP `allow_url_fopen` | `On` |
| `PHP_DISPLAY_STARTUP_ERRORS` | PHP `display_startup_errors` | `Off` |
| `PM_MAX_CHILDREN` | FPM pool `pm.max_children`; positive integer | `5` |

PHP-FPM and CLI commands run with `docker compose exec` use the same
`php.ini-production` and startup-generated configuration. Values are validated
before use; invalid values fail startup. The entrypoint retains custom files
mounted in `/usr/local/etc/php/conf.d`. If you override `PHP_INI_SCAN_DIR`,
keep `/tmp/php-image-config` in the scan path.
An extension loaded by a mounted configuration file is not removed by the
entrypoint.

## Alpine and non-root use

Alpine uses musl rather than glibc and provides BusyBox shell utilities. Check
that native binaries and scripts are compatible. Alpine's `www-data` user has
UID and GID `82`, which may affect access to bind-mounted files. Non-root
startup requires a writable `/tmp` for generated configuration. For a read-only
root filesystem, mount a separate tmpfs at `/tmp` for each PHP container.

## License

[MIT license](https://github.com/luxurydab/php-docker-image/blob/main/LICENSE).
