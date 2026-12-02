# City of Helsinki nature database and API (LTJ)

LTJ stores and serves data about natural sites and observations. It provides
a REST API, a Django admin interface, and HTML reports for the Helsinki map
service (kartta.hel.fi).

## Local development with Docker Compose

With Docker and the Compose plugin installed, run:

```sh
docker compose up --build
```

Compose starts PostGIS 17, runs the Django migrations once on startup, and
starts the development server at <http://localhost:8000/admin/>. Source
changes are picked up without rebuilding the image. Rebuild when `uv.lock`
changes. To create an admin user or run tests:

```sh
docker compose exec runserver python manage.py createsuperuser
docker compose exec runserver pytest
```

The local database uses the `postgis` volume. Use `APPLY_MIGRATIONS=0` when
you want to manage migrations manually, for example when restoring a dump.

**Upgrading an existing Compose setup:** the old configuration mounted the
named volume at the wrong path, so your database may be in an anonymous
volume. Before recreating the old database container, back it up:

```sh
docker compose exec -T postgis pg_dump -U ltj -d ltj -Fc > ltj.backup
```

Restore the dump into the new database before starting `runserver`. Do not
remove the old volume until you have verified the restore.

## VS Code devcontainer

Install the [Dev Containers extension](https://code.visualstudio.com/docs/devcontainers/containers)
and select **Dev Containers: Reopen in Container**. This uses the same
Compose database and a separate `devcontainer` target with the existing
shell and development tools. It creates `local_settings.py` from
`local_settings.py.tpl_dev` if it does not already exist. The container
does not launch Django automatically: use **Django: Migrate** and then
**Django: Runserver** from the debug panel, or run the corresponding
management commands in the terminal.

## Local development without the app container

Install [uv](https://docs.astral.sh/uv/) 0.13.8 or later, the GDAL and GEOS
shared libraries, and GNU gettext. The project uses Python 3.12. Copy
`config.env.example` to `config.env` and configure `DATABASE_URL` for your
PostGIS database. If using the Compose database on the host, start it with
`docker compose up -d --wait postgis` and find the published port with
`docker compose port postgis 5432`.

```sh
uv sync --locked
uv run --locked python manage.py migrate
uv run --locked python manage.py runserver
uv run --locked pytest
uv run --locked pytest --cov . --cov-report html
```

To compile the translations locally:

```sh
uv run --locked python manage.py compilemessages --ignore=.venv --ignore=.cache
```

Use `uv add` or `uv add --dev` to change dependencies and commit both
`pyproject.toml` and `uv.lock`.

## Production image and Platta

```sh
docker build --target production -t ltj .
```

The production target uses Helsinki's Python 3.12 GDAL base and runs
Gunicorn as the base image's non-root user on port 8000. The image does
not read `config.env` or require a production env file. Supply
`DATABASE_URL` (using the `postgis://` scheme), `SECRET_KEY`, `ALLOWED_HOSTS`,
and `SHARED_SECRET` if HMAC authentication is used, through the deployment's
environment and secrets. See `config.env.example` for setting names; do
not use its example secrets in production.

Run `python manage.py migrate --noinput` as a one-off deployment step
using the production image before starting the app replicas.
`APPLY_MIGRATIONS=1` is an alternative for a single-container deployment.

Use `/healthz` for liveness and `/readiness` for readiness. Readiness
returns HTTP 503 if the database is unavailable. Configure the probes
with a host accepted by `ALLOWED_HOSTS`.

Static assets and translations are built into the image. WhiteNoise
serves the collected assets from `/srv/app/static` at `STATIC_URL`.
Persist uploaded files on a writable volume mounted at `/srv/app/media`
(or the configured `MEDIA_ROOT`); WhiteNoise does not serve uploads.
