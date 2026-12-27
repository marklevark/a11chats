"""Weckt die Android-App über Google (FCM), wenn es etwas Neues gibt.

Synapse entscheidet nach den Push-Regeln, wann das nötig ist, und ruft dafür /_matrix/push/v1/notify
auf. An Google geht nur ein leeres Signal: kein Text, kein Absender, kein Netzwerk und keine
Kennung eines Chats. Die App holt die Nachricht danach selbst hier ab.

Läuft nur, wenn scripts/push.sh einen eigenen Firebase-Zugang hinterlegt hat.
"""

import base64
import json
import logging
import time

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding

from synapse.api.errors import Codes, HttpResponseException, SynapseError
from synapse.http.server import DirectServeJsonResource
from synapse.http.servlet import parse_json_object_from_request

logger = logging.getLogger(__name__)

SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
# Diese Fehler heißen, dass es die App auf dem Gerät nicht mehr gibt
GONE = {"UNREGISTERED", "SENDER_ID_MISMATCH"}


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def error_code(body):
    """Der genaue Fehler von FCM steht in den Einzelheiten der Antwort."""
    try:
        error = json.loads(body)["error"]
        return next((d["errorCode"] for d in error.get("details", []) if "errorCode" in d), error.get("status"))
    except (ValueError, KeyError, TypeError, AttributeError):
        return None


class Google:
    """Sendet Wecksignale im Namen des Dienstkontos."""

    def __init__(self, http, account, endpoint):
        self.http = http
        self.account = account
        self.url = f"{endpoint}/v1/projects/{account['project_id']}/messages:send"
        self.key = serialization.load_pem_private_key(account["private_key"].encode(), None)
        self.token, self.expires = None, 0

    async def access_token(self):
        now = int(time.time())
        if self.token is None or now > self.expires - 300:
            claims = {
                "iss": self.account["client_email"],
                "scope": SCOPE,
                "aud": self.account["token_uri"],
                "iat": now,
                "exp": now + 3600,
            }
            text = ".".join(b64(json.dumps(p).encode()) for p in ({"alg": "RS256", "typ": "JWT"}, claims))
            signature = self.key.sign(text.encode(), padding.PKCS1v15(), hashes.SHA256())
            r = await self.http.post_urlencoded_get_json(
                self.account["token_uri"],
                {"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": f"{text}.{b64(signature)}"},
            )
            self.token, self.expires = r["access_token"], now + int(r.get("expires_in", 3600))
        return self.token

    async def wake(self, device, urgent):
        """Liefert False, wenn es das Gerät nicht mehr gibt."""
        token = await self.access_token()
        message = {"fid": device, "data": {"wake": "1"}, "android": {"priority": "HIGH" if urgent else "NORMAL"}}
        try:
            await self.http.post_json_get_json(
                self.url, {"message": message}, headers={b"Authorization": [f"Bearer {token}".encode()]}
            )
        except HttpResponseException as e:
            code = error_code(e.response)
            if code in GONE:
                return False
            if e.code == 401:
                self.token = None
            logger.warning("FCM refused the signal: %s %s", e.code, code)
            raise
        return True


class Notify(DirectServeJsonResource):
    """Nimmt die Meldungen von Synapse an. Der Proxy lässt hier niemanden von außen durch."""

    def __init__(self, api, google):
        super().__init__()
        self.store = api._store
        self.google = google

    async def _async_render_POST(self, request):
        n = parse_json_object_from_request(request).get("notification")
        devices = n.get("devices") if isinstance(n, dict) else None
        if not isinstance(devices, list):
            raise SynapseError(400, "Missing devices", Codes.BAD_JSON)
        rejected = []
        for d in devices:
            urgent = "event_id" in n and not await self.archived(d, n.get("room_id"))
            try:
                if not await self.google.wake(d["pushkey"], urgent):
                    rejected.append(d["pushkey"])
            except Exception as e:
                # Synapse versucht es dann später noch einmal
                logger.warning("Wake-up signal not sent: %s", type(e).__name__)
                raise SynapseError(502, "FCM unavailable") from e
        return 200, {"rejected": rejected}

    async def archived(self, device, room_id):
        """Archivierte Chats melden sich nicht. Zu viele dringende Signale ohne Benachrichtigung bremst Android aus."""
        for p in await self.store.get_pushers_by_app_id_and_pushkey(device["app_id"], device["pushkey"]):
            return "m.lowpriority" in await self.store.get_tags_for_room(p.user_name, room_id)
        return False


class Offer(DirectServeJsonResource):
    """Sagt der App nach der Anmeldung, bei welchem Firebase-Projekt sie sich melden soll."""

    def __init__(self, api, google, offer):
        super().__init__()
        self.api = api
        self.google = google
        self.offer = offer

    async def _async_render_GET(self, request):
        await self.api.get_user_by_req(request)
        return 200, self.offer

    async def _async_render_POST(self, request):
        """Testsignal. Erst wenn es ankommt, verlässt sich die App auf Push."""
        user = (await self.api.get_user_by_req(request)).user.to_string()
        device = parse_json_object_from_request(request).get("device")
        if all(p.pushkey != device for p in await self.api._store.get_pushers_by_user_id(user)):
            raise SynapseError(404, "Unknown device", Codes.NOT_FOUND)
        try:
            return 200, {"sent": await self.google.wake(device, False)}
        except Exception as e:
            raise SynapseError(502, "FCM unavailable") from e


class Push:
    def __init__(self, config, api):
        with open(config["file"], encoding="utf-8") as f:
            data = json.load(f)
        google = Google(api.http_client, data["account"], config.get("endpoint", "https://fcm.googleapis.com"))
        api.register_web_resource("/_matrix/push/v1/notify", Notify(api, google))
        api.register_web_resource("/_synapse/client/a11chats/push", Offer(api, google, {**data["app"], "gateway": config["gateway"]}))
