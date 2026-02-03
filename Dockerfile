# Stage 1: Build base with WordPress + SQLite
FROM wordpress:6.4-php8.2-apache

# Install dependencies for SQLite if needed
RUN apt-get update && apt-get install -y --no-install-recommends \
    sqlite3 \
    libsqlite3-dev \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Install SQLite integration from WordPress plugin directory
RUN curl -o /tmp/sqlite.zip https://downloads.wordpress.org/plugin/sqlite-database-integration.zip \
    && unzip /tmp/sqlite.zip -d /usr/src/wordpress/wp-content/plugins/ \
    && cp /usr/src/wordpress/wp-content/plugins/sqlite-database-integration/db.php /usr/src/wordpress/wp-content/ \
    && rm /tmp/sqlite.zip

# Configure Apache to listen on 3000 instead of 80 (to match load balancer configuration)
RUN sed -i 's/80/3000/g' /etc/apache2/sites-available/000-default.conf /etc/apache2/ports.conf

# Increase max upload size
RUN echo "upload_max_filesize = 64M" > /usr/local/etc/php/conf.d/uploads.ini \
    && echo "post_max_size = 64M" >> /usr/local/etc/php/conf.d/uploads.ini

# Expose port 3000
EXPOSE 3000

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
  CMD curl -f http://localhost:3000/ || exit 1
