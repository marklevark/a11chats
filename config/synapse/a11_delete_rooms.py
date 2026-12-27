"""Löscht Chats einer Bridge auf einen Schlag.

Ohne diese Erweiterung meldet eine Bridge beim Trennen jeden Teilnehmer jeder Gruppe einzeln ab,
was bei großen Gruppen Stunden dauert. Mautrix-Bridges nutzen stattdessen diesen Aufruf, sobald
der Server ihn unter /versions anbietet. Er entfernt nur die echten Konten aus dem Chat und
merkt den Rest zum Löschen vor.

Greift auf interne Teile von Synapse zu: bei einer neuen Synapse-Version neu prüfen.
"""

import re

from synapse.api.errors import AuthError, NotFoundError
from synapse.handlers.pagination import PURGE_ROOM_ACTION_NAME
from synapse.http.servlet import RestServlet
from synapse.rest import ClientRestResource
from synapse.rest.client.versions import VersionsRestServlet
from synapse.types import UserID

# So lange erfährt ein ausgeschaltetes Handy noch, dass der Chat weg ist
KEEP_MS = 7 * 24 * 60 * 60 * 1000


class DeleteRoomServlet(RestServlet):
    PATTERNS = [re.compile("^/_matrix/client/unstable/com.beeper.yeet/rooms/(?P<room_id>[^/]*)/delete$")]
    CATEGORY = "Client API requests"

    def __init__(self, hs):
        super().__init__()
        self.auth = hs.get_auth()
        self.clock = hs.get_clock()
        self.store = hs.get_datastores().main
        self.members = hs.get_room_member_handler()
        self.tasks = hs.get_task_scheduler()

    async def on_POST(self, request, room_id):
        requester = await self.auth.get_user_by_req(request)
        room = await self.store.get_room(room_id)
        if room is None:
            raise NotFoundError("Unknown room")
        # Nur eine Bridge, und nur Chats, die sie selbst angelegt hat
        creator = await self.store.get_create_event_for_room(room_id)
        bridge = requester.app_service_id and self.store.get_app_service_by_id(requester.app_service_id)
        if not bridge or creator.sender != requester.user.to_string():
            raise AuthError(403, "Only the bridge that created this room can delete it")
        for user_id, membership in await self.store.get_local_users_related_to_room(room_id):
            # Platzhalter der Bridge bleiben bis zum Löschen einfach stehen
            if membership in ("join", "invite") and not bridge.is_interested_in_user(user_id):
                await self.members.update_membership(
                    requester, UserID.from_string(user_id), room_id, "leave", ratelimit=False
                )
        await self.tasks.schedule_task(
            PURGE_ROOM_ACTION_NAME,
            resource_id=room_id,
            timestamp=self.clock.time_msec() + KEEP_MS,
            params={"force": True},
        )
        return 200, {}


class DeleteRooms:
    def __init__(self, config, api):
        register, versions = ClientRestResource.register_servlets, VersionsRestServlet.on_GET

        def register_servlets(resource, hs, servlet_groups=None):
            register(resource, hs, servlet_groups)
            DeleteRoomServlet(hs).register(resource)

        async def on_get(servlet, request):
            code, body = await versions(servlet, request)
            features = {**body.get("unstable_features", {}), "com.beeper.room_yeeting": True}
            return code, {**body, "unstable_features": features}

        ClientRestResource.register_servlets = staticmethod(register_servlets)
        VersionsRestServlet.on_GET = on_get
