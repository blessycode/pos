from django.urls import path
from .views import sync_now, sync_receive

urlpatterns = [
    path('', sync_now, name='sync-now'),
    path('receive/', sync_receive, name='sync-receive'),
]
