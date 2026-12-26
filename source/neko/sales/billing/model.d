// SPDX-License-Identifier: Apache-2.0
module neko.sales.billing.model;

import std.algorithm : canFind;
import std.string : strip;
import uim.foundation.core.datatypes.identifiers.typed : StringId;
import neko.crm.domain.customer : CustomerId;
import neko.sales.domain.model : SalesDocumentId, DocumentAddresses;
import neko.money.domain.model : Calculation, CalculationInput, calculateDocument, isSupportedCurrency;

alias InvoiceId = StringId!"Invoice";
alias InvoiceNumber = StringId!"InvoiceNumber";
class InvalidInvoiceDraft : Exception {
    this() { super("invalid_invoice_draft"); }
}

private bool validKey(string s) {
    return s.length > 0 && s.length <= 64 && s.strip == s && !s.canFind('\0');
}

/// Calculation draft only. It cannot issue, number, post, send or pay an
/// invoice. Tax applicability and source-document integrity must be checked
/// by an authorized application service before any legally relevant use.
struct InvoiceDraft {
    string id, number, organization, customer, sourceOrder;
    string currency, paymentTermsCode;
    long createdAt, dueAt, revision = 1; // epoch seconds; 0 dueAt = unknown
    DocumentAddresses addresses;
    CalculationInput[] lines;

    @property InvoiceId typedId() const {
        return id.length ? InvoiceId.fromValue(id) : InvoiceId.init;
    }
    @property InvoiceNumber typedNumber() const {
        return number.length ? InvoiceNumber.fromValue(number) : InvoiceNumber.init;
    }
    @property CustomerId typedCustomerId() const {
        return customer.length ? CustomerId.fromValue(customer) : CustomerId.init;
    }
    @property SalesDocumentId typedSourceOrderId() const {
        return sourceOrder.length ? SalesDocumentId.fromValue(sourceOrder) : SalesDocumentId.init;
    }

    Calculation preview() {
        if (!validKey(id) || !validKey(organization) || !validKey(customer)
            || (number.length && !validKey(number))
            || (sourceOrder.length && !validKey(sourceOrder))
            || !isSupportedCurrency(currency)
            || paymentTermsCode.length > 64 || paymentTermsCode.canFind('\0')
            || createdAt < 0 || createdAt > 253402300799L
            || dueAt < 0 || dueAt > 253402300799L
            || (dueAt != 0 && dueAt < createdAt)
            || revision < 1 || revision == long.max)
            throw new InvalidInvoiceDraft;
        addresses.validate();
        // Reuse the ERP's existing minor-unit/basis-point arithmetic and
        // line count, amount, quantity, discount, tax and overflow guards.
        return calculateDocument(lines);
    }
}

unittest {
    import std.exception : assertThrown;
    import neko.money.domain.model : InvalidCalculation;
    static assert(!is(InvoiceId == InvoiceNumber));
    static assert(!is(InvoiceId == SalesDocumentId));
    InvoiceDraft draft;
    assert(!draft.typedId.isAssigned && !draft.typedNumber.isAssigned);
    draft.id = "000001"; draft.organization = "org"; draft.customer = "000123";
    draft.currency = "EUR"; draft.sourceOrder = "000045";
    draft.createdAt = 100; draft.dueAt = 200;
    draft.lines = [CalculationInput(1000, 3, 1000, 1900)];
    assert(draft.preview() == Calculation(3000, 300, 2700, 513, 3213));
    assert(draft.typedId.value == "000001" && !draft.typedNumber.isAssigned);
    assert(draft.typedSourceOrderId.value == "000045");
    draft.dueAt = 99;
    assertThrown!InvalidInvoiceDraft(draft.preview());
    draft.dueAt = 200;
    draft.currency = "eur";
    assertThrown!InvalidInvoiceDraft(draft.preview());
    draft.currency = "EUR";
    draft.lines = [];
    assertThrown!InvalidCalculation(draft.preview());
    draft.lines = [CalculationInput(1000, 0, 0, 1900)];
    assertThrown!InvalidCalculation(draft.preview());
}
