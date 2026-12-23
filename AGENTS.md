# AGENTS.md

## Repository

This repository builds an Alpine-based PHP-FPM Docker image with Composer and
configurable extensions. It is not a PHP application. The image is not yet
released. See `README.md` for contributor documentation and
`README-DOCKERHUB.md` for the separately maintained public image description.

## Layout

- `Dockerfile` installs extensions, copies Composer from its image, and installs
  the custom entrypoint.
- `versions.env` specifies floating PHP minor-version and Composer images
  and PECL extension versions. `build.sh` selects
  the PHP base image from this manifest.
- `install-extensions.sh` installs bundled and PECL extensions.
- `docker-php-entrypoint` generates temporary configuration from validated
  environment variables, selects extensions, and starts the requested command.
  Custom files in the standard PHP configuration directory are retained.
- `tests/smoke.sh` exercises image behavior, including PHP-FPM and an
  NGINX-to-FPM request.
- `.github/workflows/` contains the image build, test and publishing workflows.

PHP 8.5 and newer have built-in OPcache; the entrypoint disables it through configuration
when it is not selected. Preserve this distinction when changing extension logic.
Update both README files when image behavior or supported configuration changes,
and keep version selection, the manifest and CI consistent when changing versions.

## Validation

Build and run the smoke tests for affected PHP versions, for example:

```sh
sh build.sh 8.4
sh tests/smoke.sh local/php:8.4 8.4
```

The smoke tests require Docker and pull an NGINX image. GitHub Actions tests
native AMD64 and ARM64 images before publishing; pull requests do not publish.
