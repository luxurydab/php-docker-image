#!/bin/sh
set -eu

image=${1:?usage: smoke.sh IMAGE PHP_MINOR}
version=${2:?usage: smoke.sh IMAGE PHP_MINOR}
nginx='nginx:alpine'
name="php-image-test-$$"
dir=$(mktemp -d)
cleanup() {
    docker rm -f "$name-php" "$name-nginx" "$name-repeat" >/dev/null 2>&1 || true
    docker network rm "$name" >/dev/null 2>&1 || true
    rm -rf "$dir"
}
trap cleanup EXIT HUP INT TERM

run() { docker run --rm "$image" "$@"; }
test "$(run php -r 'echo PHP_MAJOR_VERSION, ".", PHP_MINOR_VERSION;')" = "$version"
case "$version" in
    7.4) test "$(run php -r 'echo PHP_VERSION;')" = 7.4.33 ;;
    8.0) test "$(run php -r 'echo PHP_VERSION;')" = 8.0.30 ;;
    8.1) test "$(run php -r 'echo PHP_VERSION;')" = 8.1.34 ;;
esac
test "$(run php -r 'echo basename(php_ini_loaded_file());')" = php.ini-production
run php -m > "$dir/modules" 2> "$dir/stderr"
test ! -s "$dir/stderr"
for module in apcu gd gmp intl pdo_mysql pdo_pgsql redis sodium; do
    grep -Fx "$module" "$dir/modules" >/dev/null
done
! grep -Fxi xdebug "$dir/modules" >/dev/null
test "$(run php -r 'echo (int) ini_get("opcache.enable");')" = 1
docker run --rm -e 'PHP_ENABLED_EXTENSIONS=apcu gd gmp intl pdo_mysql pdo_pgsql redis sodium xdebug' \
    "$image" php -m > "$dir/modules"
grep -Fxi xdebug "$dir/modules" >/dev/null
case "$version" in
    8.5|8.6) grep -Fx 'Zend OPcache' "$dir/modules" >/dev/null ;;
    *) if grep -Fx 'Zend OPcache' "$dir/modules" >/dev/null; then
        echo 'unexpected OPcache module' >&2; exit 1
    fi ;;
esac
test "$(docker run --rm -e PHP_ENABLED_EXTENSIONS=xdebug -e XDEBUG_MODE=off "$image" \
    php -r 'echo (int) ini_get("opcache.enable");')" = 0

all='amqp apcu bcmath exif gd gmp intl ldap memcached mongodb mysqli opcache pdo_mysql pdo_pgsql redis soap sockets sodium xdebug yaml zip'
docker run --rm -e PHP_ENABLED_EXTENSIONS="$all" "$image" php -m > "$dir/modules" 2> "$dir/stderr"
test ! -s "$dir/stderr"
for module in $all; do
    case "$module" in opcache) module='Zend OPcache' ;; esac
    grep -Fxi "$module" "$dir/modules" >/dev/null
done

test "$(docker run --rm -e PHP_ENABLED_EXTENSIONS=redis "$image" \
    php -r 'echo (int) extension_loaded("redis"), ":", (int) extension_loaded("xdebug"), ":", (int) ini_get("opcache.enable");')" = 1:0:0
if docker run --rm -e PHP_ENABLED_EXTENSIONS=does_not_exist "$image" php -v > "$dir/out" 2>&1; then
    echo 'missing extension unexpectedly succeeded' >&2; exit 1
fi
grep -F 'extension not available' "$dir/out" >/dev/null
docker run --rm -e 'PHP_ENABLED_EXTENSIONS=redis redis' "$image" php -m > "$dir/modules" 2> "$dir/stderr"
test ! -s "$dir/stderr"
test "$(grep -c '^redis$' "$dir/modules")" = 1
docker run --rm -e 'PHP_ENABLED_EXTENSIONS=xdebug opcache' "$image" php -m > "$dir/modules" 2> "$dir/stderr"
test ! -s "$dir/stderr"
if docker run --rm -e 'PHP_MEMORY_LIMIT=128M
display_errors=On' "$image" php -v > "$dir/out" 2>&1; then
    echo 'unsafe configuration value unexpectedly succeeded' >&2; exit 1
fi

actual=$(docker run --rm \
    -e PHP_MEMORY_LIMIT=256M -e PHP_SHORT_OPEN_TAG=On -e PHP_UPLOAD_MAX_FILESIZE=12M \
    -e PHP_MAX_EXECUTION_TIME=33 -e PHP_MAX_INPUT_TIME=61 -e PHP_MAX_INPUT_VARS=1234 \
    -e PHP_DISPLAY_ERRORS=On -e PHP_POST_MAX_SIZE=14M -e PHP_ALLOW_URL_FOPEN=Off \
    -e PHP_DISPLAY_STARTUP_ERRORS=On "$image" php -r '
        foreach (["memory_limit", "short_open_tag", "upload_max_filesize",
            "max_input_vars", "display_errors", "post_max_size",
            "allow_url_fopen", "display_startup_errors"] as $key) {
            echo ini_get($key), "|";
        }')
test "$actual" = '256M|1|12M|1234|1|14M||1|'
docker run --rm -e PHP_MAX_EXECUTION_TIME=33 -e PHP_MAX_INPUT_TIME=61 "$image" php-fpm -i > "$dir/phpinfo"
grep -Fx 'max_execution_time => 33 => 33' "$dir/phpinfo" >/dev/null
grep -Fx 'max_input_time => 61 => 61' "$dir/phpinfo" >/dev/null
run composer --version >/dev/null
docker run --rm -e PM_MAX_CHILDREN=8 "$image" php-fpm -tt > "$dir/fpm" 2>&1
grep -E 'pm.max_children = 8' "$dir/fpm" >/dev/null
docker run --rm --user 82:82 -e PM_MAX_CHILDREN=8 "$image" php-fpm -tt > "$dir/fpm" 2>&1
grep -E 'pm.max_children = 8' "$dir/fpm" >/dev/null
docker run --rm -e PM_MAX_CHILDREN=2 "$image" php-fpm -tt > "$dir/fpm" 2>&1
grep -F 'pm.max_spare_servers = 2' "$dir/fpm" >/dev/null
docker run --rm --user 82:82 "$image" php -v > "$dir/out" 2> "$dir/stderr"
test ! -s "$dir/stderr"
docker create --name "$name-repeat" "$image" php -m >/dev/null
docker start -a "$name-repeat" > "$dir/first"
docker start -a "$name-repeat" > "$dir/second"
cmp "$dir/first" "$dir/second"

mkdir "$dir/conf" "$dir/app"
printf 'precision=13\n' > "$dir/conf/custom.ini"
chmod 755 "$dir" "$dir/conf" "$dir/app"
docker run --rm -v "$dir/conf:/usr/local/etc/php/conf.d" "$image" php -r \
    'exit(ini_get("precision") === "13" ? 0 : 1);'
docker run --rm -e PHP_ENABLED_EXTENSIONS=xdebug -e XDEBUG_MODE=off \
    -v "$dir/conf:/usr/local/etc/php/conf.d" "$image" php -r \
    'exit(ini_get("precision") === "13" ? 0 : 1);'
test -f "$dir/conf/custom.ini"
printf '%s\n' '<?php echo basename(php_ini_loaded_file()), ":", (int) extension_loaded("pdo_mysql"), ":", (int) extension_loaded("redis"), ":", ini_get("memory_limit");' > "$dir/app/index.php"
cat > "$dir/nginx.conf" <<'EOF'
events {}
http {
    server {
        listen 8080;
        location / {
            include /etc/nginx/fastcgi_params;
            fastcgi_param SCRIPT_FILENAME /var/www/html/index.php;
            fastcgi_pass php:9000;
        }
    }
}
EOF
docker network create "$name" >/dev/null
docker run -d --name "$name-php" --network "$name" --network-alias php \
    -e PM_MAX_CHILDREN=1 -e PHP_ENABLED_EXTENSIONS=pdo_mysql -e PHP_MEMORY_LIMIT=96M \
    --user 82:82 -v "$dir/app:/var/www/html:ro" "$image" >/dev/null
docker run -d --name "$name-nginx" --network "$name" \
    -v "$dir/nginx.conf:/etc/nginx/nginx.conf:ro" "$nginx" >/dev/null
attempt=0
until docker exec "$name-nginx" wget -qO- http://127.0.0.1:8080/ > "$dir/response"; do
    attempt=$((attempt + 1))
    [ "$attempt" -lt 30 ] || { docker logs "$name-php"; docker logs "$name-nginx"; exit 1; }
    sleep 1
done
expected='php.ini-production:1:0:96M'
test "$(cat "$dir/response")" = "$expected"
test "$(docker exec "$name-php" php /var/www/html/index.php)" = "$expected"
docker stop -t 10 "$name-php" >/dev/null
test "$(docker inspect -f '{{.State.ExitCode}}' "$name-php")" = 0
echo "PHP $version smoke tests passed"
