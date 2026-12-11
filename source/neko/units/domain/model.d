module neko.units.domain.model;
class InvalidUnit : Exception { this(){super("invalid_unit_conversion");} }
struct Unit { string code, dimension; long factor; }
// Factors refer to the smallest supported unit in each dimension.
immutable Unit[] units = [Unit("EA","count",1),Unit("KG","mass",1000),Unit("G","mass",1),Unit("M","length",1000),Unit("CM","length",10),Unit("MM","length",1),Unit("L","volume",1000),Unit("ML","volume",1),Unit("H","time",3600),Unit("MIN","time",60),Unit("S","time",1)];
struct Quantity { long numerator, denominator; }
private long gcd(long a,long b){while(b){auto r=a%b;a=b;b=r;}return a;}
Quantity convert(string from,string target,long numerator,long denominator){
 if(numerator<0||numerator>1_000_000_000_000L||denominator<1||denominator>1_000_000_000L)throw new InvalidUnit;
 Unit a,b;foreach(u;units){if(u.code==from)a=u;if(u.code==target)b=u;}
 if(!a.factor||!b.factor||a.dimension!=b.dimension)throw new InvalidUnit;
 // Bounds above guarantee that both products fit in signed 64-bit integers.
 long n=numerator*a.factor,d=denominator*b.factor;auto g=gcd(n,d);return Quantity(n/g,d/g);
}
unittest {
 import std.exception : assertThrown;
 assert(convert("KG","G",3,2)==Quantity(1500,1));
 assert(convert("MIN","H",1,1)==Quantity(1,60));
 assert(convert("M","CM",0,1)==Quantity(0,1));
 assertThrown!InvalidUnit(convert("KG","L",1,1));
 assertThrown!InvalidUnit(convert("KG","G",1,0));
 assertThrown!InvalidUnit(convert("X","G",1,1));
 assertThrown!InvalidUnit(convert("H","S",1_000_000_000_001L,1));
}
