"""Ruft für die Web-App Linkvorschauen und Kartenbilder ab.

Auf dem Handy lädt die App beides selbst. Im Browser geht das nicht: Fremde Seiten sperren den
Zugriff, und OpenStreetMap verlangt vom Browser die Adresse der Seite, also die dieses Servers.

Nur der Besitzer darf abrufen, und nur öffentliche Adressen. Gespeichert und protokolliert wird
nichts, auch bei Fehlern steht keine Adresse im Protokoll.
"""

import logging
from urllib.parse import urlsplit

from twisted.internet import defer, protocol
from twisted.web.client import ResponseDone
from twisted.web.http import PotentialDataLoss
from twisted.web.http_headers import Headers

from synapse.api.errors import AuthError, Codes, SynapseError
from synapse.http.client import SimpleHttpClient
from synapse.http.server import DirectServeJsonResource, finish_request
from synapse.http.servlet import parse_integer, parse_json_object_from_request
from synapse.logging.context import make_deferred_yieldable

logger = logging.getLogger(__name__)

# Von einer Seite genügt der Anfang. Bilder darüber verwirft die App.
PAGE, PICTURE, TILE = 2 * 1024 * 1024, 8 * 1024 * 1024 + 1, 512 * 1024
# Mehr gibt die App einer fremden Seite nicht mit
PASSED = ("User-Agent", "Accept", "Accept-Language")
TILES = "https://tile.openstreetmap.org"
# So möchte OpenStreetMap Apps erkennen. Über den Server steht nichts darin.
AGENT = "A11Chats (+https://github.com/tp-97/a11chats)"


class Reader(protocol.Protocol):
    """Liest höchstens [limit] Bytes, von einer Seite nur den Kopf."""

    def __init__(self, limit, page):
        self.limit, self.page = limit, page
        self.body = bytearray()
        self.done = defer.Deferred()

    def dataReceived(self, data):
        if self.done.called:
            return
        seen = max(len(self.body) - 6, 0)
        self.body += data
        if len(self.body) >= self.limit or self.page and b"</head" in self.body[seen:].lower():
            # Erst das Ergebnis: Das Abbrechen meldet sofort eine verlorene Verbindung
            self.done.callback(None)
            self.stop()

    def stop(self):
        if self.transport:
            self.transport.abortConnection()

    def connectionLost(self, reason=protocol.connectionDone):
        if self.done.called:
            return
        # Manche Server sagen nicht, wann alles da ist, und schließen nur die Verbindung
        ok = reason.check(ResponseDone, PotentialDataLoss)
        self.done.callback(None) if ok else self.done.errback(reason)


class Web(DirectServeJsonResource):
    def __init__(self, config, api):
        super().__init__()
        self.api = api
        self.owner = config["owner"]
        self.ports = config.get("ports", [80, 443])
        hs = api._hs
        self.reactor = hs.get_reactor()
        # Ein eigener Client: Für Push darf Synapse sich selbst aufrufen (ip_range_whitelist), ein Link darf das nie.
        # Weiterleitungen verfolgt die App, damit jede Adresse neu geprüft wird.
        self.http = SimpleHttpClient(
            hs, treq_args={"allow_redirects": False}, ip_blocklist=hs.config.server.ip_range_blocklist
        )
        api.register_web_resource("/_synapse/client/a11chats/web", self)

    async def allow(self, request):
        user = await self.api.get_user_by_req(request)
        if user.user.to_string() != self.owner:
            raise AuthError(403, "Only the owner can use this", Codes.FORBIDDEN)

    async def fetch(self, url, headers, limit=None):
        """Liefert Antwort und Inhalt, höchstens [limit] Bytes."""
        try:
            r = await self.http.request("GET", url, headers=Headers({k: [v] for k, v in headers.items()}))
            kind = (r.headers.getRawHeaders("Content-Type") or [""])[0]
            page = "html" in kind.lower()
            reader = Reader(limit or (PAGE if page else PICTURE), page)
            r.deliverBody(reader)
            reader.done.addTimeout(20, self.reactor)
            try:
                await make_deferred_yieldable(reader.done)
            except defer.TimeoutError:
                reader.stop()
                raise
            return r, kind, bytes(reader.body)
        except Exception as e:
            logger.info("Nothing fetched: %s", type(e).__name__)
            raise SynapseError(502, "The page can't be reached", Codes.UNKNOWN)

    def reply(self, request, body, headers):
        request.setResponseCode(200)
        for name, value in headers.items():
            request.setHeader(name, value)
        request.setHeader("Content-Length", str(len(body)))
        request.write(body)
        finish_request(request)

    async def _async_render_GET(self, request):
        """Ein Kartenbild. Der Browser hebt es auf, wie es OpenStreetMap möchte."""
        await self.allow(request)
        z, x, y = (parse_integer(request, name, required=True) for name in "zxy")
        if z > 19 or x >= 1 << z or y >= 1 << z:
            raise SynapseError(400, "No such tile", Codes.INVALID_PARAM)
        r, kind, body = await self.fetch(f"{TILES}/{z}/{x}/{y}.png", {"User-Agent": AGENT}, TILE)
        # Eine Absage kommt als Bild mit diesem Vermerk
        if r.code != 200 or kind != "image/png" or r.headers.hasHeader("x-blocked"):
            raise SynapseError(502, "The map isn't available", Codes.UNKNOWN)
        self.reply(request, body, {"Content-Type": kind, "Cache-Control": "private, max-age=604800"})

    async def _async_render_POST(self, request):
        """Eine Seite oder ein Bild daraus. Die Adresse steht im Inhalt, damit sie in keinem Protokoll landet."""
        await self.allow(request)
        j = parse_json_object_from_request(request)
        url, wanted = j.get("url"), j.get("headers")
        try:
            u = urlsplit(url)
            port = u.port or (443 if u.scheme == "https" else 80)
            good = u.scheme in ("http", "https") and u.hostname and "@" not in u.netloc and port in self.ports
        except (ValueError, TypeError, AttributeError):
            good = False
        if not good or not isinstance(wanted, dict):
            raise SynapseError(400, "This address can't be fetched", Codes.INVALID_PARAM)
        headers = {k: v for k, v in wanted.items() if k in PASSED and isinstance(v, str) and v.isprintable()}
        r, kind, body = await self.fetch(url, headers)
        # Fremde Inhalte gibt der Server nie als eigene Seite aus
        self.reply(request, body, {
            "Content-Type": "application/octet-stream",
            "X-Content-Type-Options": "nosniff",
            "Cache-Control": "no-store",
            "X-A11-Status": str(r.code),
            "X-A11-Type": kind,
            "X-A11-Location": (r.headers.getRawHeaders("Location") or [""])[0],
        })
