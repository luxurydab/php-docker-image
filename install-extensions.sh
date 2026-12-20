#!/bin/sh
set -eu
. /tmp/versions.env

apk add --no-cache \
    freetype gmp icu-data-full icu-libs libjpeg-turbo libmemcached-libs \
    libpng libpq libxml2 libzip openldap rabbitmq-c yaml
apk add --no-cache --virtual .php-build-deps \
    $PHPIZE_DEPS curl freetype-dev gmp-dev icu-dev libjpeg-turbo-dev \
    libmemcached-dev libpng-dev libxml2-dev libzip-dev linux-headers openldap-dev \
    postgresql-dev rabbitmq-c-dev yaml-dev zlib-dev

docker-php-ext-configure gd --with-freetype --with-jpeg
docker-php-ext-install -j"$(nproc)" bcmath exif gd gmp intl ldap mysqli pdo_mysql pdo_pgsql soap sockets zip
if php -r 'exit(PHP_VERSION_ID < 80500 ? 0 : 1);'; then
    docker-php-ext-install -j"$(nproc)" opcache
fi

install_pecl() {
    package=$1 version=$2 expected=${3:?missing PECL SHA-256 digest}
    archive="/tmp/$package-$version.tgz"
    curl -fsSL --retry 5 --retry-all-errors -o "$archive" "https://pecl.php.net/get/$package-$version.tgz"
    actual=$(sha256sum "$archive")
    if [ "${actual%% *}" != "$expected" ]; then
        echo "SHA-256 mismatch for $package-$version.tgz" >&2
        exit 1
    fi
    mkdir "/tmp/$package-src"
    tar -xzf "$archive" -C "/tmp/$package-src" --strip-components=1
    (
        cd "/tmp/$package-src"
        phpize
        ./configure
        make -j"$(nproc)"
        make install
    )
    rm -rf "/tmp/$package-src"
    rm "$archive"
}

install_pecl redis "$REDIS_VERSION" "$REDIS_SHA256"
install_pecl apcu "$APCU_VERSION" "$APCU_SHA256"
install_pecl amqp "$AMQP_VERSION" "$AMQP_SHA256"
install_pecl mongodb "$MONGODB_VERSION" "$MONGODB_SHA256"
install_pecl yaml "$YAML_VERSION" "$YAML_SHA256"
install_pecl memcached "$MEMCACHED_VERSION" "$MEMCACHED_SHA256"
install_pecl xdebug "$XDEBUG_VERSION" "$XDEBUG_SHA256"

for extension in bcmath exif gd gmp intl ldap mysqli opcache pdo_mysql pdo_pgsql soap sockets zip sodium; do
    rm -f "$PHP_INI_DIR/conf.d/docker-php-ext-$extension.ini"
done
apk del --no-network .php-build-deps
rm -rf /tmp/pear
