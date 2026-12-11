module neko.crm.details.model;
import std.algorithm : canFind;
import std.string : strip;
class InvalidDetail : Exception { this(){super("invalid_detail");} }
struct PartnerDetail {
    string id, partner, kind, category, name, street, postal, city, country, email, phone, channel;
    long revision=1;
    void validate() const {
        if(!id.length || id.length>64 || !partner.length || partner.length>64 || revision<1 || revision==long.max) throw new InvalidDetail;
        foreach(s;[name,street,postal,city,country,email,phone,channel,category]) if(s.length>256 || s.canFind('\0')) throw new InvalidDetail;
        if(kind=="address") {
            if(!["billing","shipping","other"].canFind(category) || !street.strip.length || !city.strip.length || country.length!=2 || email.length || phone.length || channel.length) throw new InvalidDetail;
            foreach(c;country) if(c<'A'||c>'Z') throw new InvalidDetail;
        } else if(kind=="contact") {
            if(!["general","sales","purchase","finance"].canFind(category) || !name.strip.length || street.length || postal.length || city.length || country.length || !["none","email","phone"].canFind(channel)) throw new InvalidDetail;
            if(email.length && (!email.canFind('@') || email.canFind(' '))) throw new InvalidDetail;
            if((channel=="email"&&!email.length)||(channel=="phone"&&!phone.length)) throw new InvalidDetail;
        } else throw new InvalidDetail;
    }
}
