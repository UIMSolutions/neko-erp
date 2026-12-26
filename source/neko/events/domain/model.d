module neko.events.domain.model;

import std.uuid : UUID;
import uim.foundation.core.datatypes.identifiers.typed : StringId, UuidId;

// Persisted outbox IDs are opaque text. UUIDs are opt-in for producers that
// explicitly create UUID identities; do not normalize older stored IDs.
alias EventId = StringId!"IntegrationEvent";
alias EventUuid = UuidId!"IntegrationEvent";

struct IntegrationEvent {
    string id, tenant, eventType, payload;

    @property EventId typedId() const {
        return id.length ? EventId.fromValue(id) : EventId.init;
    }

    /// Strict UUID view for callers whose contract explicitly requires a UUID.
    EventUuid uuidId() const {
        return EventUuid.parse(id);
    }

    /// New UUID producer boundary; retain the existing textual outbox format.
    static IntegrationEvent fromUuid(UUID id, string tenant, string eventType, string payload) {
        auto typed = EventUuid.fromValue(id);
        return IntegrationEvent(typed.toString(), tenant, eventType, payload);
    }
}

unittest {
    import std.exception : assertThrown;
    auto generated = IntegrationEvent.fromUuid(UUID("12345678-1234-1234-1234-123456789abc"),
                                               "tenant-a", "inventory.test.v1", "{}");
    assert(generated.id == "12345678-1234-1234-1234-123456789abc");
    assert(generated.typedId.value == generated.id && generated.uuidId.isAssigned);
    assert(generated.tenant == "tenant-a" && generated.eventType == "inventory.test.v1" && generated.payload == "{}");
    assertThrown!Exception(IntegrationEvent.fromUuid(UUID.init, "tenant-a", "inventory.test.v1", "{}"));
    assert(!IntegrationEvent.init.typedId.isAssigned);

    auto legacy = IntegrationEvent("000123", "tenant-a", "legacy.v1", "{}");
    assert(legacy.typedId.value == "000123");
    assertThrown!Exception(legacy.uuidId());
    auto upper = IntegrationEvent("12345678-1234-1234-1234-123456789ABC", "tenant-a", "legacy.v1", "{}");
    assert(upper.typedId.value == upper.id && upper.typedId != generated.typedId);
    assert(upper.uuidId == generated.uuidId);
    static assert(!is(EventId == EventUuid));
}
