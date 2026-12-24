#!/bin/sh
set -eu
cd "$(dirname "$0")"
. ./versions.env
version=${1:?usage: sh build.sh PHP_MINOR [IMAGE_TAG]}
case "$version" in
    7.4) base=$PHP_7_4_IMAGE ;;
    8.0) base=$PHP_8_0_IMAGE ;;
    8.1) base=$PHP_8_1_IMAGE ;;
    8.2) base=$PHP_8_2_IMAGE ;;
    8.3) base=$PHP_8_3_IMAGE ;;
    8.4) base=$PHP_8_4_IMAGE ;;
    8.5) base=$PHP_8_5_IMAGE ;;
    8.6) base=$PHP_8_6_IMAGE ;;
    *) echo "Unsupported PHP version: $version" >&2; exit 1 ;;
esac
docker build --pull --no-cache --build-arg "PHP_IMAGE=$base" \
    --build-arg "COMPOSER_IMAGE=$COMPOSER_IMAGE" \
    -t "${2:-local/php:$version}" .
