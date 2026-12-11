module neko.crm.finance.model;
import std.algorithm : canFind;
class InvalidFinance : Exception { this(){super("invalid_finance");} }
bool validIban(string s){
    if(s.length<15 || s.length>34) return false;
    if(s[0]<'A'||s[0]>'Z'||s[1]<'A'||s[1]>'Z'||s[2]<'0'||s[2]>'9'||s[3]<'0'||s[3]>'9') return false;
    int rem;
    foreach(c;s[4..$]~s[0..4]){
        if(c>='0'&&c<='9') rem=(rem*10+c-'0')%97;
        else if(c>='A'&&c<='Z') rem=(rem*100+c-'A'+10)%97;
        else return false;
    }
    return rem==1;
}
struct FinancialDetail {
    string id,partner,kind,label,value,bic;
    long netDays,discountDays,discountBps,revision;
    void validate() const {
        if(!partner.length||partner.length>64||id.length>64||!label.length||label.length>200||value.length>100||revision<0||revision==long.max) throw new InvalidFinance;
        if(kind=="bank"){
            if(!validIban(value)||netDays||discountDays||discountBps) throw new InvalidFinance;
            if(bic.length){if(bic.length!=8&&bic.length!=11) throw new InvalidFinance;foreach(i,c;bic) if(!((c>='A'&&c<='Z')||(i>=6&&c>='0'&&c<='9'))) throw new InvalidFinance;}
        }else if(kind=="tax"){
            if(!value.length||bic.length||netDays||discountDays||discountBps) throw new InvalidFinance;
        }else if(kind=="terms"){
            if(!["transfer","direct_debit","cash"].canFind(value)||bic.length||netDays<0||netDays>365||discountDays<0||discountDays>netDays||discountBps<0||discountBps>10000||((discountDays==0)!=(discountBps==0))) throw new InvalidFinance;
        }else throw new InvalidFinance;
    }
}
unittest {assert(validIban("DE89370400440532013000"));assert(!validIban("DE89370400440532013001"));assert(!validIban("DE89 370400440532013000"));}
