"""Zeigt der App, wie weit die Bridges beim Laden alter Nachrichten sind.

Die Bridges melden das selbst nicht. Die Zahlen stehen aber in ihren Datenbanken, die hier nur
gelesen werden. Inhalte, Namen und Nummern verlassen den Server dabei nicht.
"""

import re
import time
from contextlib import closing

from synapse.http.servlet import RestServlet
from synapse.rest import ClientRestResource

# Älter als zehn Minuten gilt als nachgeladen, nicht als neue Nachricht
COUNT = """
SELECT (SELECT count(*) FROM message),
       (SELECT count(*) FROM portal WHERE mxid IS NOT NULL),
       (SELECT count(*) FROM user_login),
       (SELECT count(*) FROM (SELECT timestamp FROM message ORDER BY rowid DESC LIMIT 20) x
         WHERE timestamp < (extract(epoch FROM now()) - 600) * 1000000000)
"""
# WhatsApp schickt alles auf einmal, deshalb ist nur hier bekannt, wie viel noch kommt
WAITING = """
SELECT coalesce(sum(greatest(least(w.n, %s) - coalesce(m.n, 0), 0)), 0)
  FROM (SELECT user_login_id, chat_jid, count(*) n FROM whatsapp_history_sync_message GROUP BY user_login_id, chat_jid) w
  LEFT JOIN (SELECT room_receiver, room_id, count(*) n FROM message GROUP BY room_receiver, room_id) m
    ON m.room_id = w.chat_jid AND m.room_receiver IN (w.user_login_id, '')
"""


def read(connect, network, limit):
    with closing(connect(network)) as db:
        db.set_session(readonly=True, autocommit=True)
        cur = db.cursor()
        cur.execute(COUNT)
        messages, chats, logins, old = cur.fetchone()
        waiting = None
        if network == "whatsapp":
            cur.execute(WAITING, (limit,))
            waiting = int(cur.fetchone()[0])
    return {"messages": messages, "chats": chats, "logins": logins, "old": old, "waiting": waiting}


class Status:
    """Merkt sich die letzten Stände und erkennt daran, ob noch geladen wird."""

    def __init__(self):
        self.seen = {}

    def update(self, network, now, n):
        """Liefert den Stand für die App oder nichts, wenn gerade nichts geladen wird."""
        last = self.seen.get(network)
        if last is None or n["messages"] < last["messages"]:
            last = {"messages": n["messages"], "grew": None}
        elif n["messages"] > last["messages"]:
            last = {"messages": n["messages"], "grew": now if n["old"] > 10 else last["grew"]}
        self.seen[network] = last
        if not n["logins"]:
            return None
        growing = last["grew"] is not None and now - last["grew"] < 90
        if n["waiting"] or (n["waiting"] is None and growing):
            return {"messages": n["messages"], "chats": n["chats"], "waiting": n["waiting"]}
        return None


class ImportStatusServlet(RestServlet):
    PATTERNS = [re.compile("^/_matrix/client/unstable/org.a11chats/import$")]
    CATEGORY = "Client API requests"

    def __init__(self, hs, api, config):
        super().__init__()
        self.auth = hs.get_auth()
        self.api = api
        self.config = config
        self.args = dict(hs.config.database.get_single_database().config["args"])
        self.status = Status()
        self.cached = (0, {})

    def connect(self, network):
        import psycopg2

        a = self.args
        return psycopg2.connect(
            dbname=network, user=a["user"], password=a["password"], host=a["host"], connect_timeout=3,
            options="-c statement_timeout=5000",
        )

    def collect(self):
        out = {}
        for network in self.config["networks"]:
            try:
                now = self.status.update(network, time.time(), read(self.connect, network, self.config["limit"]))
            except Exception:
                # Die Bridge hat ihre Tabellen vielleicht noch nicht angelegt
                continue
            if now:
                out[network] = now
        return out

    async def on_GET(self, request):
        await self.auth.get_user_by_req(request)
        # Mehrere Geräte lösen nicht mehrere Abfragen aus
        if time.time() - self.cached[0] > 4:
            self.cached = (time.time(), self.cached[1])
            self.cached = (time.time(), await self.api.defer_to_thread(self.collect))
        # accounts: Jedes Konto hat eigene Chats (split_portals), die App darf mehrere je Netzwerk verbinden
        return 200, {"networks": self.cached[1], "accounts": True}


class ImportStatus:
    def __init__(self, config, api):
        register = ClientRestResource.register_servlets

        def register_servlets(resource, hs, servlet_groups=None):
            register(resource, hs, servlet_groups)
            ImportStatusServlet(hs, api, config).register(resource)

        ClientRestResource.register_servlets = staticmethod(register_servlets)
