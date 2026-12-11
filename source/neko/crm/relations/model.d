module neko.crm.relations.model;
import std.algorithm : canFind;
class InvalidRelation : Exception { this(){super("invalid_partner_relation");} }
struct PartnerRelation {
    string partner, target, kind;
    bool active=true;
    long starts, ends, revision;
    void validate() const {
        if(!partner.length || partner.length>64 || target.length>64 || revision<0 || revision==long.max) throw new InvalidRelation;
        if(target.length) {
            if(partner==target || !["parent_company","business_partner","service_provider"].canFind(kind) || starts<0 || (ends!=0 && ends<=starts)) throw new InvalidRelation;
        } else if(!["customer","supplier","prospect","carrier","service_provider","partner"].canFind(kind) || starts || ends) throw new InvalidRelation;
    }
}
