"""Zeigt dem Besitzer in der App, wann der Server zuletzt gesichert wurde.

Den Stand schreibt scripts/backup.sh. Synapse liest nur diese eine Datei und kommt weder an die
Sicherung noch an deren Passwort.
"""

import json

from synapse.api.errors import AuthError, Codes
from synapse.http.server import DirectServeJsonResource


class Backup(DirectServeJsonResource):
    def __init__(self, config, api):
        super().__init__()
        self.api = api
        self.owner = config["owner"]
        self.ready = config["ready"]
        self.state = config.get("state", "/data/backup.json")
        api.register_web_resource("/_synapse/client/a11chats/backup", self)

    def read(self):
        """last: letzte geglückte Sicherung oder 0, tried: letzter Versuch."""
        try:
            with open(self.state, encoding="utf-8") as f:
                j = json.load(f)
            return {"on": True, "last": int(j["last"]), "tried": int(j["tried"]), "ok": bool(j["ok"])}
        except (OSError, ValueError, KeyError, TypeError):
            return {"on": self.ready, "last": 0, "tried": 0, "ok": True}

    async def _async_render_GET(self, request):
        user = await self.api.get_user_by_req(request)
        if user.user.to_string() != self.owner:
            raise AuthError(403, "Only the owner can see the backup", Codes.FORBIDDEN)
        return 200, self.read()
