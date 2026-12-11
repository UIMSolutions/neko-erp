module neko.purchase.supplierquotes.service;
import neko.purchase.supplierquotes.model;
import neko.purchase.supplierquotes.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
import std.datetime : Clock;
final class SupplierQuoteService {
 private SupplierQuoteStore store;private AuthorizationPort access;private ModuleAccess modules;private IdGenerator ids;
 this(SupplierQuoteStore s,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!f.actor.length||!modules.enabled(f.tenant,"purchase"))throw new SupplierQuoteForbidden;return f;}
 SupplierQuote[] list(string token,string rfqId){return store.list(checked(token,"purchase.supplierquotes.read"),checked(token,"purchase.rfqs.read"),checked(token,"purchase.requisitions.read"),rfqId);}
 SupplierQuote create(string token,SupplierQuote q,string correlation){q.id=ids.next();q.created=Clock.currTime.toUnixTime();q.validate();return store.create(checked(token,"purchase.supplierquotes.create"),checked(token,"purchase.rfqs.read"),checked(token,"purchase.requisitions.read"),q,correlation);}
}
