FROM php:8.3-apache

# System deps + PHP extensions (pgsql for Supabase Postgres)
RUN apt-get update && apt-get install -y \
    libpq-dev \
    unzip \
    git \
    && docker-php-ext-install pdo_pgsql pgsql opcache \
    && a2enmod rewrite \
    && rm -rf /var/lib/apt/lists/*
RUN { echo 'opcache.enable=1'; echo 'opcache.memory_consumption=128'; echo 'opcache.interned_strings_buffer=8'; echo 'opcache.max_accelerated_files=10000'; echo 'opcache.validate_timestamps=1'; echo 'opcache.revalidate_freq=60'; } > /usr/local/etc/php/conf.d/opcache.ini

# Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Install PHP deps first (better layer caching)
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader --no-scripts

# App code
COPY . .

# Laravel writable dirs + Apache docroot = public/
RUN chown -R www-data:www-data storage bootstrap/cache \
    && chmod -R 775 storage bootstrap/cache \
    && sed -i 's|/var/www/html|/var/www/html/public|g' /etc/apache2/sites-available/000-default.conf \
    && sed -i 's|AllowOverride None|AllowOverride All|g' /etc/apache2/apache2.conf

EXPOSE 80

# Render sets $PORT: bind Apache to it, run pending migrations, then serve.
CMD ["sh", "-c", "sed -i \"s/80/${PORT:-80}/g\" /etc/apache2/ports.conf /etc/apache2/sites-available/000-default.conf && (php artisan config:cache || true) && (php artisan view:cache || true) && php artisan migrate --force && apache2-foreground"]
