module neko.events.application.ports;
import neko.events.domain.model;
interface EventWriter { void append(IntegrationEvent event); }
interface EventHandler { void handle(IntegrationEvent event); }
struct FailedEvent { string id; string eventType; int attempts; }
interface EventDispatcher {
    bool dispatchOne(string tenant);
    FailedEvent[] failed(string tenant);
    bool retry(string tenant,string id);
}
