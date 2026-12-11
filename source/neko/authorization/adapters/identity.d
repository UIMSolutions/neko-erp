module neko.authorization.adapters.identity;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.iam.application.service : IdentityService;
final class IdentityAuthorization : AuthorizationPort {
    private IdentityService iam;
    this(IdentityService iam) { this.iam = iam; }
    AccessFilter filter(string token, string permission) { return iam.accessFilter(token, permission); }
}
