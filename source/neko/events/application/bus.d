module neko.events.application.bus;
import neko.events.application.ports;
import neko.events.domain.model;
import std.exception : enforce;
final class EventBus : EventHandler {
    private EventHandler[][string] handlers;
    void subscribe(string eventType, EventHandler handler) {
        enforce(eventType.length && handler !is null, "invalid_subscription");
        handlers[eventType] ~= handler;
    }
    void handle(IntegrationEvent event) {
        auto list = event.eventType in handlers;
        enforce(list !is null, "unknown_event_type");
        foreach(handler; *list) handler.handle(event);
    }
}

unittest {
    final class Capture : EventHandler {
        IntegrationEvent[] received;
        void handle(IntegrationEvent event) { received ~= event; }
    }
    auto capture = new Capture;
    auto bus = new EventBus;
    bus.subscribe("inventory.test.v1", capture);
    bus.handle(IntegrationEvent("000123", "tenant-a", "inventory.test.v1", "{}"));
    bus.handle(IntegrationEvent("12345678-1234-1234-1234-123456789ABC", "tenant-b", "inventory.test.v1", "{}"));
    assert(capture.received[0].id == "000123");
    assert(capture.received[1].id == "12345678-1234-1234-1234-123456789ABC");
    assert(capture.received[1].tenant == "tenant-b");
}
