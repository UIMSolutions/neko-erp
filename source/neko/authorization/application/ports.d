module neko.authorization.application.ports;
import neko.authorization.domain.model;
interface AuthorizationPort {
    AccessFilter filter(string token, string permission);
}
