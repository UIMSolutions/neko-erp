module neko.money.domain.model;

import std.algorithm : canFind;

/// Current ERP operational currency policy. Keep exact case and membership
/// consistent across sales, purchasing, pricing, forecasts and draft billing.
bool isSupportedCurrency(string currency) {
    return ["EUR", "USD", "GBP", "CHF"].canFind(currency);
}
unittest {
    foreach (code; ["EUR", "USD", "GBP", "CHF"]) assert(isSupportedCurrency(code));
    foreach (code; ["", "eur", " EUR", "JPY", "EU", "EUR\0"]) assert(!isSupportedCurrency(code));
}
class InvalidCalculation : Exception { this(){super("invalid_calculation");} }
struct Calculation { long subtotal, discount, net, tax, gross; }
// Nonnegative minor units, basis points, round half up per line.
private long rate(long amount,long bps){return (amount/10000)*bps+((amount%10000)*bps+5000)/10000;}
Calculation calculateLine(long unitMinor,long quantity,long discountBps,long taxBps){
 if(unitMinor<0||unitMinor>1_000_000_000_000L||quantity<1||quantity>1_000_000L||discountBps<0||discountBps>10000||taxBps<0||taxBps>10000)throw new InvalidCalculation;
 // Subtotal <= 10^18, gross <= 2*10^18. Split rate multiplication to avoid overflow.
 Calculation c;c.subtotal=unitMinor*quantity;c.discount=rate(c.subtotal,discountBps);c.net=c.subtotal-c.discount;c.tax=rate(c.net,taxBps);c.gross=c.net+c.tax;return c;
}
unittest {
 import std.exception : assertThrown;
 assert(calculateLine(1000,3,1000,1900)==Calculation(3000,300,2700,513,3213));
 assert(calculateLine(1,1,5000,1900)==Calculation(1,1,0,0,0));
 assert(calculateLine(1,1,0,5000).tax==1);
 assert(calculateLine(1_000_000_000_000L,1_000_000,0,10000).gross==2_000_000_000_000_000_000L);
 assertThrown!InvalidCalculation(calculateLine(1,1,10001,0));
 assertThrown!InvalidCalculation(calculateLine(1,0,0,0));
}
struct CalculationInput { long unitMinor,quantity,discountBps,taxBps; }
// Sum individually rounded lines; fail closed on any aggregate overflow.
Calculation calculateDocument(CalculationInput[] lines){
 if(!lines.length||lines.length>20)throw new InvalidCalculation;
 Calculation total;
 foreach(l;lines){auto c=calculateLine(l.unitMinor,l.quantity,l.discountBps,l.taxBps);
  if(c.gross>long.max-total.gross||c.subtotal>long.max-total.subtotal)throw new InvalidCalculation;
  total.subtotal+=c.subtotal;total.discount+=c.discount;total.net+=c.net;total.tax+=c.tax;total.gross+=c.gross;
 }return total;
}
unittest {
 auto c=calculateDocument([CalculationInput(1000,3,1000,1900),CalculationInput(1,1,0,5000)]);
 assert(c==Calculation(3001,300,2701,514,3215));
}
