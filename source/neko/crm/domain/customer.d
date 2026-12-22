module neko.crm.domain.customer;
import std.string : strip;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

alias CustomerId = StringId!"Customer";
class InvalidCustomer : Exception { this(string msg) { super(msg); } }
struct Customer {
    private CustomerId _id;
    private string _name, _organization;
    private string _kind, _role, _number, _status;
    private long _version;
    this(string id, string name, string organization = "", string kind="organization", string role="customer", long revision=1, string number="", string status="active") {
        if(!["person","organization"].canFind(kind) || !["customer","supplier","both","prospect"].canFind(role) || revision<1 || name.canFind('\0')) throw new InvalidCustomer("invalid_partner");
        if(!["active","inactive","archived"].canFind(status)) throw new InvalidCustomer("invalid_status");
        _status=status; _number=number; _kind=kind; _role=role; _version=revision;
        _organization = organization;
        if (!id.length || !name.strip.length || name.length > 200)
            throw new InvalidCustomer("Name required (max. 200 UTF-8 bytes)");
        _id = CustomerId.fromValue(id); _name = name.strip;
    }
    @property string status() const { return _status; }
    @property string number() const { return _number; }
    @property string kind() const { return _kind; }
    @property string role() const { return _role; }
    @property long revision() const { return _version; }
    @property string organization() const { return _organization; }
    // Keep REST, database and existing repository contracts string-valued.
    @property string id() const { return _id.isAssigned ? _id.value : ""; }
    @property CustomerId typedId() const { return _id; }
    @property string name() const { return _name; }
}
unittest {
    import std.exception : assertThrown;
    assert(Customer("1", " ACME ").name == "ACME");
    assertThrown!InvalidCustomer(Customer("1", " "));
    assertThrown!InvalidCustomer(Customer("", "ACME"));
    auto customer = Customer("000123", "ACME");
    assert(customer.id == "000123");
    assert(customer.typedId == CustomerId.fromValue("000123"));
    assert(Customer.init.id == "" && !Customer.init.typedId.isAssigned);
    static assert(!is(CustomerId == StringId!"Product"));
    assert(Customer("legacy-id", "ACME").id == "legacy-id");
}

bool validTransition(string from, string target) {
    return (from=="active" && target=="inactive") || (from=="inactive" && (target=="active" || target=="archived")) || (from=="archived" && target=="inactive");
}
unittest {
    assert(validTransition("active","inactive"));
    assert(!validTransition("active","archived"));
    assert(!validTransition("archived","active"));
    assert(validTransition("archived","inactive"));
}
