module app;

import neko.pim.domain.model : Product, ProductId, MaterialNumber;
import neko.crm.domain.customer : Customer, CustomerId;
import neko.events.domain.model : IntegrationEvent, EventUuid;
import neko.inventory.model : ReservationId, ReceiptMovementId, reservationIdentity, receiptMovementIdentity;
import neko.sales.deliveries.model : DeliveryLine, DeliveryLineNumber;
import neko.purchase.receipts.model : GoodsReceiptLine, ReceiptLineNumber;
import uim.foundation.core.datatypes.identifiers.typed : LongId, TypedIdentifier;
import uim.core.datatypes.jsons.convert : toJson, fromIdentifierJson;

void main() {
    // Existing ERP IDs and business numbers remain strings at domain/wire boundaries.
    Product product;
    product.id = "product-1";
    product.number = "000123";
    product.name = "Test";
    product.kind = "goods";
    product.unit = "EA";
    product.validate();
    auto pid = product.typedId;
    auto number = product.typedNumber;
    assert(fromIdentifierJson!ProductId(toJson(pid)).value == product.id);
    assert(fromIdentifierJson!MaterialNumber(toJson(number)).value == "000123");
    static assert(!is(ProductId == MaterialNumber));

    Customer customer = Customer("000123", "Test");
    assert(customer.typedId.value == "000123");
    static assert(!is(CustomerId == ProductId));

    IntegrationEvent event;
    event.id = "12345678-1234-1234-1234-123456789abc";
    auto eventId = event.uuidId;
    assert(fromIdentifierJson!EventUuid(toJson(eventId)) == eventId);
    assert(event.typedId.value == event.id);
    assert(IntegrationEvent("000123", "tenant-a", "legacy.v1", "{}").typedId.value == "000123");
    // Not every existing event ID is contractually a UUID; no persistence migration here.

    // Numeric table keys are a separate optional representation, not the ERP revision field.
    alias TableId = LongId!"TableRow";
    auto zero = TableId.fromValue(0);
    assert(zero.isAssigned && !TableId.init.isAssigned);
    assert(fromIdentifierJson!TableId(toJson(zero)) == zero);

    // Real Inventory positions and composite IDs, not synthetic UUID conversions.
    auto deliveryLine = DeliveryLine(20, 1).typedLineNo;
    auto receiptLine = GoodsReceiptLine(20, 1).typedLineNo;
    assert(fromIdentifierJson!DeliveryLineNumber(toJson(deliveryLine)) == deliveryLine);
    assert(fromIdentifierJson!ReceiptLineNumber(toJson(receiptLine)) == receiptLine);
    static assert(!is(DeliveryLineNumber == ReceiptLineNumber));
    static assert(!is(ReservationId == ReceiptMovementId));
    auto reservation = reservationIdentity("tenant-a", "000123", 20);
    assert(reservation.isAssigned && reservation.value.lineNo == 20);
    assert(reservation != reservationIdentity("tenant-b", "000123", 20));
    assert(reservation != reservationIdentity("tenant-a", "123", 20));
    assert(!reservationIdentity("tenant-a", "000123", 0).isAssigned);
    auto receipt = receiptMovementIdentity("tenant-a", "000123", 20);
    assert(receipt.isAssigned && receipt.value.receiptId == "000123");
    assert(receipt != receiptMovementIdentity("tenant-a", "000123", 19));
    assert(!receiptMovementIdentity("tenant-a", "000123", 21).isAssigned);

    // Tenant-local IDs must remain distinguishable without concatenation/collision.
    struct TenantProductKey {
        enum isIdentifierKey = true;
        string tenant;
        string id;
    }
    alias TenantProductId = TypedIdentifier!("TenantProduct", TenantProductKey);
    auto first = TenantProductId.fromValue(TenantProductKey("tenant-a", product.id));
    auto other = TenantProductId.fromValue(TenantProductKey("tenant-b", product.id));
    assert(first.isAssigned && first != other);
    assert(!TenantProductId.init.isAssigned);
}
