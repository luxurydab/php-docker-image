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

php_minor=$(php -r 'echo PHP_MAJOR_VERSION, ".", PHP_MINOR_VERSION;')

install_pecl() {
    package=$1 version=$2 expected=${3:?missing PECL SHA-256 digest}
    archive="/tmp/$package-$version.tgz"
    curl -fsSL --retry 5 --retry-all-errors -o "$archive" "${4:-https://pecl.php.net/get}/$package-$version.tgz"
    actual=$(sha256sum "$archive")
    if [ "${actual%% *}" != "$expected" ]; then
        echo "SHA-256 mismatch for $package-$version.tgz" >&2
        exit 1
    fi
    mkdir "/tmp/$package-src"
    tar -xzf "$archive" -C "/tmp/$package-src" --strip-components=1
    (
        cd "/tmp/$package-src"
        # Restore aliases removed in PHP 8.6 for YAML 2.3.0 and Memcached 3.4.0.
        case "$package:$php_minor" in
            yaml:8.6|memcached:8.6)
                export CPPFLAGS="${CPPFLAGS:-} -Dzval_dtor=zval_ptr_dtor_nogc -DXtOffsetOf=offsetof"
                ;;
        esac
        if [ "$package:$php_minor" = memcached:8.6 ]; then
            # PHP 8.6 passes the session save path as a zend_string.
            sed -i -e 's/strstr(save_path,/strstr(ZSTR_VAL(save_path),/' \
                -e 's/memcached_servers_parse(save_path)/memcached_servers_parse(ZSTR_VAL(save_path))/' \
                -e 's/"memc-session:%s", save_path/"memc-session:%s", ZSTR_VAL(save_path)/' \
                php_memcached_session.c
        fi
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
case "$php_minor" in
    7.4|8.0) install_pecl mongodb "$MONGODB_LEGACY_VERSION" "$MONGODB_LEGACY_SHA256" ;;
    8.1) install_pecl mongodb "$MONGODB_8_1_VERSION" "$MONGODB_8_1_SHA256" ;;
    *) install_pecl mongodb "$MONGODB_VERSION" "$MONGODB_SHA256" ;;
esac
install_pecl yaml "$YAML_VERSION" "$YAML_SHA256"
install_pecl memcached "$MEMCACHED_VERSION" "$MEMCACHED_SHA256"
case "$php_minor" in
    7.4) install_pecl xdebug "$XDEBUG_7_4_VERSION" "$XDEBUG_7_4_SHA256" ;;
    8.6) install_pecl xdebug "$XDEBUG_8_6_VERSION" "$XDEBUG_8_6_SHA256" https://xdebug.org/files ;;
    *) install_pecl xdebug "$XDEBUG_VERSION" "$XDEBUG_SHA256" ;;
esac

for extension in bcmath exif gd gmp intl ldap mysqli opcache pdo_mysql pdo_pgsql soap sockets zip sodium; do
    rm -f "$PHP_INI_DIR/conf.d/docker-php-ext-$extension.ini"
done
apk del --no-network .php-build-deps
rm -rf /tmp/pear
