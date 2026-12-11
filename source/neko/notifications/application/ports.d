module neko.notifications.application.ports;
import neko.notifications.domain.model;
interface NotificationStore {
    Notification[] list(string tenant,string recipient,string before);
    long unread(string tenant,string recipient);
    void markRead(string tenant,string recipient,string[] ids);
    void append(string tenant,string recipient,string eventId,string templateKey);
}
