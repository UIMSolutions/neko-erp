module neko.iam.application.ports;
import neko.iam.domain.model;
import neko.iam.domain.advanced;
interface IdentityStore {
 Grant[] grants(string tenant); Relationship[] relationships(string tenant);
 void putGrant(string tenant, Grant g); void putRelationship(string tenant, Relationship r);
 Tenant[] tenants(); User[] users(string tenant); Role[] roles(string tenant); Organization[] organizations(string tenant);
 void putTenant(Tenant t); void provision(Tenant t, User admin, Role role);
 void putUser(string tenant, User u); void putRole(string tenant, Role r); void putOrganization(string tenant, Organization o);
}
interface Credentials { string random(); string hash(string password); bool verify(string encoded,string password); }
