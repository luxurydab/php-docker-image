ARG PHP_IMAGE
ARG COMPOSER_IMAGE
FROM ${COMPOSER_IMAGE} AS composer
FROM ${PHP_IMAGE}

COPY versions.env /tmp/versions.env
COPY install-extensions.sh /tmp/install-extensions.sh
RUN sh /tmp/install-extensions.sh && rm /tmp/versions.env /tmp/install-extensions.sh

COPY --from=composer /usr/bin/composer /usr/local/bin/composer
COPY --chmod=755 docker-php-entrypoint /usr/local/bin/docker-php-entrypoint
ENTRYPOINT ["docker-php-entrypoint"]
CMD ["php-fpm"]
