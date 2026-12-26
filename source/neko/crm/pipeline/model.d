// SPDX-License-Identifier: Apache-2.0
module neko.crm.pipeline.model;

import std.algorithm : canFind;
import std.string : strip;
import uim.foundation.core.datatypes.identifiers.typed : StringId;
import neko.crm.domain.customer : CustomerId;
import neko.money.domain.model : isSupportedCurrency;

alias LeadId = StringId!"Lead";
alias OpportunityId = StringId!"Opportunity";

class InvalidPipeline : Exception {
    this() { super("invalid_pipeline"); }
}

private bool validKey(string value) {
    return value.length > 0 && value.length <= 64
        && value.strip == value && !value.canFind('\0');
}

private bool validText(string value, size_t limit) {
    return value.length <= limit && !value.canFind('\0');
}

/// An estimate, not a financial posting. An empty currency means unknown,
/// not a zero-valued forecast in the tenant's default currency.
struct ForecastAmount {
    string currency;
    long amountMinor;

    void validate() const {
        if (currency.length == 0) {
            if (amountMinor != 0) throw new InvalidPipeline;
        } else if (!isSupportedCurrency(currency) || amountMinor < 0
                   || amountMinor > 1_000_000_000_000L) {
            throw new InvalidPipeline;
        }
    }
}

enum LeadState { open, qualified, disqualified }
enum OpportunityState { open, won, lost }

/// Unknown is distinct from an explicit legacy do-not-contact flag.
/// Even notProhibited is not consent or permission to send a message.
enum ContactRestriction { unknown, prohibited, notProhibited }

struct ContactRestrictions {
    ContactRestriction email, bulkEmail, phone, fax, postalMail, marketingMaterials;

    void validate() const {
        foreach (value; [email, bulkEmail, phone, fax, postalMail, marketingMaterials])
            if (value != ContactRestriction.unknown &&
                value != ContactRestriction.prohibited &&
                value != ContactRestriction.notProhibited)
                throw new InvalidPipeline;
    }
}

/// Domain model only. Tenant isolation, actor permissions, identity resolution
/// and optimistic concurrency must be enforced by future application ports.
struct Lead {
    string id, organization, subject, companyName, customer;
    string qualificationNotes;
    ForecastAmount estimate;
    long estimatedCloseAt; // UTC epoch seconds; 0 = unknown
    LeadState state = LeadState.open;
    ContactRestrictions restrictions;
    long revision = 1;

    @property LeadId typedId() const {
        return id.length ? LeadId.fromValue(id) : LeadId.init;
    }
    @property CustomerId typedCustomerId() const {
        return customer.length ? CustomerId.fromValue(customer) : CustomerId.init;
    }

    void validate() const {
        if (!validKey(id) || !validKey(organization) || !subject.strip.length
            || !validText(subject, 200) || !validText(companyName, 200)
            || !validText(qualificationNotes, 2000)
            || (customer.length && !validKey(customer))
            || estimatedCloseAt < 0 || estimatedCloseAt > 253402300799L
            || revision < 1 || revision == long.max)
            throw new InvalidPipeline;
        if (state != LeadState.open && state != LeadState.qualified &&
            state != LeadState.disqualified) throw new InvalidPipeline;
        if (state == LeadState.qualified && !customer.length) throw new InvalidPipeline;
        estimate.validate();
        restrictions.validate();
    }
}

struct Opportunity {
    string id, organization, customer, subject, originatingLead;
    string customerNeed, proposedSolution;
    ForecastAmount estimate;
    long estimatedCloseAt; // UTC epoch seconds; 0 = unknown
    long closeProbabilityBps = -1; // -1 = unknown; 0..10000 = 0..100%
    OpportunityState state = OpportunityState.open;
    long revision = 1;

    @property OpportunityId typedId() const {
        return id.length ? OpportunityId.fromValue(id) : OpportunityId.init;
    }
    @property CustomerId typedCustomerId() const {
        return customer.length ? CustomerId.fromValue(customer) : CustomerId.init;
    }
    @property LeadId typedOriginatingLeadId() const {
        return originatingLead.length ? LeadId.fromValue(originatingLead) : LeadId.init;
    }

    void validate() const {
        if (!validKey(id) || !validKey(organization) || !validKey(customer)
            || !subject.strip.length || !validText(subject, 200)
            || (originatingLead.length && !validKey(originatingLead))
            || !validText(customerNeed, 2000) || !validText(proposedSolution, 2000)
            || estimatedCloseAt < 0 || estimatedCloseAt > 253402300799L
            || closeProbabilityBps < -1 || closeProbabilityBps > 10000
            || revision < 1 || revision == long.max)
            throw new InvalidPipeline;
        if (state != OpportunityState.open && state != OpportunityState.won &&
            state != OpportunityState.lost) throw new InvalidPipeline;
        estimate.validate();
    }
}

// Proposed minimal state rules, not a port or authorization decision.
bool validLeadTransition(LeadState from, LeadState target) {
    return from == LeadState.open &&
        (target == LeadState.qualified || target == LeadState.disqualified);
}
bool validOpportunityTransition(OpportunityState from, OpportunityState target) {
    return from == OpportunityState.open &&
        (target == OpportunityState.won || target == OpportunityState.lost);
}

unittest {
    import std.exception : assertThrown;
    static assert(!is(LeadId == OpportunityId));
    static assert(!is(LeadId == CustomerId));
    assert(!Lead.init.typedId.isAssigned && !Opportunity.init.typedOriginatingLeadId.isAssigned);

    Lead lead;
    lead.id = "000123"; lead.organization = "org"; lead.subject = "New request";
    lead.validate();
    assert(lead.typedId.value == "000123");
    assert(!lead.typedCustomerId.isAssigned);
    assert(lead.restrictions.email == ContactRestriction.unknown);
    lead.restrictions.email = ContactRestriction.prohibited;
    lead.validate();
    lead.state = LeadState.qualified;
    assertThrown!InvalidPipeline(lead.validate());
    lead.customer = "000001";
    lead.validate();
    assert(lead.typedCustomerId == CustomerId.fromValue("000001"));
    lead.organization = "";
    assertThrown!InvalidPipeline(lead.validate());

    Opportunity opportunity;
    opportunity.id = "000123"; opportunity.organization = "org";
    opportunity.customer = "000001"; opportunity.subject = "Consulting";
    opportunity.originatingLead = "000123";
    opportunity.estimate = ForecastAmount("EUR", 123456);
    opportunity.validate();
    assert(opportunity.typedOriginatingLeadId == LeadId.fromValue("000123"));
    assert(opportunity.typedCustomerId == CustomerId.fromValue("000001"));
    opportunity.closeProbabilityBps = 10000;
    opportunity.validate();
    opportunity.closeProbabilityBps = 10001;
    assertThrown!InvalidPipeline(opportunity.validate());
    opportunity.closeProbabilityBps = -2;
    assertThrown!InvalidPipeline(opportunity.validate());
    opportunity.closeProbabilityBps = 0;
    opportunity.state = cast(OpportunityState) 255;
    assertThrown!InvalidPipeline(opportunity.validate());

    ForecastAmount.init.validate();
    ForecastAmount("EUR", 0).validate();
    assertThrown!InvalidPipeline(ForecastAmount("", 1).validate());
    assertThrown!InvalidPipeline(ForecastAmount("EUR", -1).validate());
    assertThrown!InvalidPipeline(ForecastAmount("eur", 1).validate());
    ContactRestrictions flags;
    flags.email = cast(ContactRestriction) 255;
    assertThrown!InvalidPipeline(flags.validate());
    assert(validLeadTransition(LeadState.open, LeadState.qualified));
    assert(!validLeadTransition(LeadState.qualified, LeadState.open));
    assert(validOpportunityTransition(OpportunityState.open, OpportunityState.won));
    assert(!validOpportunityTransition(OpportunityState.won, OpportunityState.lost));
}
