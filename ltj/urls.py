from django.urls import include, path
from django.contrib import admin
from django.db import transaction
from django.utils.translation import gettext_lazy as _
from helsinki_health_endpoints.views import healthz, readiness

from nature.api import router

urlpatterns = [
    path("auth/", include("social_django.urls", namespace="social")),
    path("helauth/", include("helusers.urls")),
    path("admin/", admin.site.urls),
    path("v1/", include(router.urls)),
    path("ltj/", include("nature.urls")),
    # Check liveness and handle database errors even when ATOMIC_REQUESTS is on.
    path("healthz", transaction.non_atomic_requests(healthz), name="healthz"),
    path("readiness", transaction.non_atomic_requests(readiness), name="readiness"),
]

admin.site.site_title = _("Luontotietojärjestelmä site admin")
admin.site.site_url = "/admin"
