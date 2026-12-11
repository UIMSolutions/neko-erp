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
