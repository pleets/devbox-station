ARG PHP_VERSION=8.4

FROM php:${PHP_VERSION}-apache

ENV PHP_INI_SCAN_DIR /usr/local/etc/php/conf.d:/usr/local/etc/php/conf.host.d

# `service apache2 start` launches Apache with `env -i`, which drops Docker
# environment variables. Without this export, mod_php scans only the compiled-in
# directory (/usr/local/etc/php/conf.d) and never loads host-mounted ini files
# such as conf.host.d/xdebug.ini. The CLI is unaffected because it keeps
# PHP_INI_SCAN_DIR from the container environment.
RUN printf '\n# Keep host-mounted PHP ini files visible to mod_php\nexport PHP_INI_SCAN_DIR="%s"\n' "$PHP_INI_SCAN_DIR" >> /etc/apache2/envvars

COPY --from=composer /usr/bin/composer /usr/bin/composer

ARG NODE_VERSION=24
ENV NODE_VERSION ${NODE_VERSION}

##########################################################################################
# Nuxt.js configuration
#
# NUXT_PORT is by default 3000.
# NUXT_PORT in docker-compose only change the way you access from outside the container.
##########################################################################################
ENV NUXT_HOST=0.0.0.0

# copy scripts and binaries
COPY ./bin/ /usr/local/bin/
COPY ./etc/apache2/apache2.conf /etc/apache2/apache2.conf
COPY ./etc/apache2/docker-vhosts /etc/apache2/docker-vhosts
RUN chmod +x /usr/local/bin/*

RUN apt-get -y update \
    && apt-get -y install \
    libpng-dev \
    libzip-dev \
    libxml2-dev \
    libicu-dev \
    libgmp3-dev \
    libssl-dev \
    libsodium-dev \
    && apt clean

RUN apt-get -y install \
    --no-install-recommends \
    iputils-ping  \
     vim-tiny \
     wget \
     w3m \
     zip unzip \
     openssl

# playwright
RUN apt-get -y install \
     fonts-liberation \
     libasound2 \
     libatk-bridge2.0-0 \
     libatk1.0-0 \
     libatspi2.0-0 \
     libcairo2 \
     libcups2 \
     libdbus-1-3 \
     libdrm2 \
     libfontconfig1 \
     libgbm1 \
     libglib2.0-0 \
     libgtk-3-0 \
     libnspr4 \
     libnss3 \
     libpango-1.0-0 \
     libpangocairo-1.0-0 \
     libx11-6 \
     libxcb1 \
     libxcomposite1 \
     libxdamage1 \
     libxext6 \
     libxfixes3 \
     libxkbcommon0 \
     libxrandr2 \
     libxrender1 \
     libxshmfence1

RUN rm -rf /var/lib/apt/lists/*

RUN a2enmod rewrite headers
RUN docker-php-ext-install pdo_mysql intl
RUN docker-php-ext-install gd gmp ftp

RUN docker-php-ext-install sodium
RUN docker-php-ext-install xml zip

RUN pecl install redis && docker-php-ext-enable redis

# Laravel Reverb needs the CLI pcntl extension
RUN docker-php-ext-install pcntl

# Create the directory for nvm
RUN mkdir -p /opt/nvm

# Set up nvm environment variables globally
ENV NVM_DIR /opt/nvm

# Install nvm
RUN curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.1/install.sh | bash

# Activate nvm in bash profiles (nvm CLI in login shells)
RUN echo "export NVM_DIR=${NVM_DIR}" >> /etc/profile.d/nvm.sh \
    && echo '[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" && [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"' >> /etc/profile.d/nvm.sh \
    && chmod +x /etc/profile.d/nvm.sh

# Install Node.js and expose node/npm/npx on PATH for non-login shells (entrypoint, deploy scripts)
RUN . "$NVM_DIR/nvm.sh" \
    && nvm install ${NODE_VERSION} \
    && ln -sf "$(command -v node)" /usr/local/bin/node \
    && ln -sf "$(command -v npm)" /usr/local/bin/npm \
    && ln -sf "$(command -v npx)" /usr/local/bin/npx

ARG PUID=1000
ENV PUID ${PUID}
ARG PGID=1000
ENV PGID ${PGID}

RUN useradd -u ${PUID} -g www-data -m appuser

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

#---------------------
# Xdebug Installation
#---------------------
# refer to https://xdebug.org/docs/compat
# normalizae PHP version to major.minor format for xdebug version selection
RUN PHP_SHORT_VERSION=$(php -r "echo PHP_MAJOR_VERSION.'.'.PHP_MINOR_VERSION;") \
    && \
    case "$PHP_SHORT_VERSION" in \
        "7.4" | "8.0" | "8.1") \
            XDEBUG_VERSION="xdebug-3.2.0" \
            ;; \
        "8.2" | "8.3" | "8.4" | "8.5") \
            XDEBUG_VERSION="xdebug-3.5.0" \
            ;; \
        *) \
            XDEBUG_VERSION="xdebug" \
            ;; \
    esac \
    && echo "${XDEBUG_VERSION}" > /opt/xdebug_version

RUN pecl install $(cat /opt/xdebug_version)
RUN mkdir -p /var/tmp/xdebug

USER appuser

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

CMD tail -f /dev/null
