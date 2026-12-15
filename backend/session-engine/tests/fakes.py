"""Test-only video provider and Core API doubles."""
from __future__ import annotations
from integrations.p1_client import BookingRecord, Identity, P1ClientInterface, RoomAuthorization
from core.errors import NotAParticipantError, UnauthenticatedError
from providers.video.video_provider import VideoProvider

class FakeVideoProvider(VideoProvider):
    """Zero-config provider used until real Agora credentials exist, so the
    app boots and is fully testable without any external service."""

    def create_room(self, session_id: str) -> str:
        return f"room-{session_id}"

    def generate_token(self, *, channel_name: str, user_id: str, ttl_seconds: int):
        from providers.video.video_provider import VideoToken
        import time

        return VideoToken(token=f"fake-token-{channel_name}-{user_id}", channel_name=channel_name,
                           uid=user_id, expires_at=time.time() + ttl_seconds)

    def revoke_room(self, channel_name: str) -> None:
        return None

    def estimated_cost_per_minute(self, participant_count: int) -> float:
        return 0.0


class FakeP1Client(P1ClientInterface):
    """In-memory Core API fixture."""

    def __init__(self) -> None:
        self._identities: dict[str, Identity] = {}
        self._bookings: dict[str, BookingRecord] = {}
        self._participants: dict[str, set[str]] = {}

    def register_identity(self, token: str, identity: Identity) -> None:
        self._identities[token] = identity

    def register_booking(self, booking: BookingRecord) -> None:
        self._bookings[booking.booking_id] = booking

    def register_participant(self, session_id: str, user_id: str) -> None:
        self._participants.setdefault(session_id, set()).add(user_id)

    async def verify_token(self, bearer_token: str) -> Identity:
        identity = self._identities.get(bearer_token)
        if identity is None or identity.account_status != "ACTIVE":
            raise UnauthenticatedError("Invalid or expired token")
        return identity

    async def authorize_room_access(self, bearer_token: str, session_id: str) -> RoomAuthorization:
        identity = await self.verify_token(bearer_token)
        if not await self.is_session_participant(identity.user_id, session_id):
            raise NotAParticipantError()
        return RoomAuthorization(session_id, f"room-{session_id}", identity.user_id, "PARTICIPANT", identity.tier, identity.tier, "SCHEDULED")

    async def get_booking(self, booking_id: str) -> BookingRecord:
        booking = self._bookings.get(booking_id)
        if booking is None:
            raise NotAParticipantError("Booking not found")
        return booking

    async def check_tier_compatible(self, user_ids: list[str]) -> bool:
        tiers = {
            identity.tier
            for identity in self._identities.values()
            if identity.user_id in user_ids
        }
        return len(tiers) <= 1

    async def is_session_participant(self, user_id: str, session_id: str) -> bool:
        return user_id in self._participants.get(session_id, set())

    async def notify_session_completed(self, session_id: str, participant_ids: list[str]) -> None:
        return None

    async def notify_session_cancelled(self, session_id: str, reason: str) -> None:
        return None
