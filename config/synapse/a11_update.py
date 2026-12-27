"""Lässt den Besitzer den Server aus der App heraus aktualisieren.

Synapse führt dabei nichts aus und bekommt keine zusätzlichen Rechte. Es legt nur einen leeren
Merker ab, den scripts/update.sh außerhalb der Container abholt. Was eingespielt wird, entscheidet
allein das Skript: die neueste Version mit gültiger Signatur.

Läuft nur, wenn es mit scripts/update.sh on eingeschaltet ist.
"""

import json
import logging
import os
import time

from synapse.api.errors import AuthError, Codes, SynapseError
from synapse.http.server import DirectServeJsonResource
from synapse.http.servlet import parse_boolean

logger = logging.getLogger(__name__)

RUNNING = {"waiting", "checking", "downloading", "backup", "installing"}


class Update(DirectServeJsonResource):
    def __init__(self, config, api):
        super().__init__()
        self.api = api
        self.owner = config["owner"]
        self.version = config["version"]
        self.source = config["source"]
        self.state = config.get("state", "/data/update.json")
        self.request = config.get("request", "/data/update.request")
        self.latest, self.checked = None, 0
        api.register_web_resource("/_synapse/client/a11chats/update", self)

    async def allow(self, request):
        user = await self.api.get_user_by_req(request)
        if user.user.to_string() != self.owner:
            raise AuthError(403, "Only the owner can update the server", Codes.FORBIDDEN)

    def job(self):
        """Stand des letzten oder laufenden Updates."""
        try:
            # cron sieht jede Minute nach
            waiting = time.time() - os.lstat(self.request).st_mtime < 180
            return {"phase": "waiting" if waiting else "stalled", "version": "", "error": "", "at": 0}
        except FileNotFoundError:
            pass
        try:
            with open(self.state, encoding="utf-8") as f:
                j = json.load(f)
            return {k: j[k] for k in ("phase", "version", "error", "at")}
        except (OSError, ValueError, KeyError, TypeError):
            return None

    async def look(self):
        """Fragt höchstens alle fünf Minuten nach der neuesten Version."""
        if time.time() - self.checked < 300:
            return
        r = await self.api.http_client.get_json(self.source, headers={b"Accept": [b"application/vnd.github+json"]})
        found = any(f["name"].endswith("-server.tar.gz") for f in r["assets"])
        self.latest = {"version": r["tag_name"].removeprefix("v"), "notes": (r.get("body") or "").strip()} if found else None
        self.checked = time.time()

    async def _async_render_GET(self, request):
        await self.allow(request)
        failed = False
        if parse_boolean(request, "check", default=False):
            try:
                await self.look()
            except Exception as e:
                logger.warning("Looking for updates failed: %s", type(e).__name__)
                failed = True
        return 200, {"installed": self.version, "latest": self.latest, "job": self.job(), "check_failed": failed}

    async def _async_render_POST(self, request):
        await self.allow(request)
        job = self.job()
        if job and job["phase"] in RUNNING:
            raise SynapseError(409, "An update is already running", Codes.UNKNOWN)
        with open(self.request, "w", encoding="utf-8"):
            pass
        os.utime(self.request)
        return 200, {}
