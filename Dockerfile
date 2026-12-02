# syntax=docker/dockerfile:1
FROM ghcr.io/astral-sh/uv:0.13.8@sha256:5cc1805e2426484abca4ad46ea783bab281fdb225fd82d8ce6d66a81254bac85 AS uv
FROM python:3.12-slim-bookworm AS appbase

ENV DJANGO_SETTINGS_MODULE=ltj.settings \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1 \
    UV_PYTHON_DOWNLOADS=never

RUN apt-get update && apt-get install -y --no-install-recommends \
        gettext libgdal32 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 1000 bew

COPY --from=uv /uv /uvx /usr/local/bin/
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/ltj-entrypoint
ENTRYPOINT ["ltj-entrypoint"]
EXPOSE 8000

FROM appbase AS development

ENV UV_PROJECT_ENVIRONMENT=/home/bew/.venv
ENV PATH="${UV_PROJECT_ENVIRONMENT}/bin:${PATH}"
WORKDIR /home/bew/bew

COPY pyproject.toml uv.lock ./
RUN uv sync --locked && chown -R bew:bew /home/bew
COPY --chown=bew:bew . .

USER bew
CMD ["python", "manage.py", "runserver", "0.0.0.0:8000"]

FROM development AS devcontainer

USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
        gdal-bin git locales netcat-openbsd postgresql-client sudo vim zsh \
    && rm -rf /var/lib/apt/lists/* \
    && localedef -i en_US -f UTF-8 en_US.UTF-8 \
    && localedef -i fi_FI -f UTF-8 fi_FI.UTF-8 \
    && usermod -aG sudo -s /usr/bin/zsh bew \
    && echo '%sudo ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/sudo_nopasswd \
    && chmod 0440 /etc/sudoers.d/sudo_nopasswd
COPY --chown=bew:bew zshrc /home/bew/.zshrc
ENV LANG=en_US.UTF-8
USER bew

FROM helsinki.azurecr.io/ubi9/python-312-gdal AS production

ENV DJANGO_DISABLE_CONFIG_FILES=1 \
    DJANGO_SETTINGS_MODULE=ltj.settings \
    MEDIA_ROOT=/srv/app/media \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    SERVE_STATIC_FILES=1 \
    STATIC_ROOT=/srv/app/static \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1 \
    UV_PROJECT_ENVIRONMENT=/opt/app-root \
    UV_PYTHON_DOWNLOADS=never
ENV PATH="${UV_PROJECT_ENVIRONMENT}/bin:${PATH}"
WORKDIR /app

USER root
COPY --from=uv /uv /usr/local/bin/
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/ltj-entrypoint
COPY pyproject.toml uv.lock ./
RUN dnf install -y gettext \
    && dnf clean all \
    && uv sync --locked --no-dev --group prod
COPY . .
RUN SECRET_KEY=collectstatic-only python manage.py collectstatic --noinput \
    && python manage.py compilemessages \
    && install -d -o default -g 0 -m 0775 "$MEDIA_ROOT"

USER default
EXPOSE 8000/tcp
ENTRYPOINT ["ltj-entrypoint"]
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--access-logfile", "-", "ltj.wsgi:application"]
