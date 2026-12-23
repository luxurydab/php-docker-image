ARG PHP_IMAGE
ARG COMPOSER_IMAGE
FROM ${COMPOSER_IMAGE} AS composer
FROM ${PHP_IMAGE}

COPY versions.env /tmp/versions.env
COPY install-extensions.sh /tmp/install-extensions.sh
RUN apk upgrade --no-cache \
    && sh /tmp/install-extensions.sh \
    && rm /tmp/versions.env /tmp/install-extensions.sh

COPY --from=composer /usr/bin/composer /usr/local/bin/composer
ENV PHPRC="${PHP_INI_DIR}/php.ini-production" \
    PHP_INI_SCAN_DIR="${PHP_INI_DIR}/conf.d:/tmp/php-image-config"
COPY --chmod=755 docker-php-entrypoint /usr/local/bin/docker-php-entrypoint
ENTRYPOINT ["docker-php-entrypoint"]
CMD ["php-fpm"]
