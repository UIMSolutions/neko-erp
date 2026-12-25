module neko.files.model;
import std.algorithm : canFind, endsWith, startsWith;
import std.datetime.systime : SysTime;
import std.datetime.date : DateTime;
import std.datetime.timezone : UTC;

class FileProblem : Exception { this(string code){super(code);} }
final class FileNotFound : FileProblem { this(){super("file_not_found");} }
final class FileForbidden : FileProblem { this(){super("forbidden");} }
final class FileInvalid : FileProblem { this(string code){super(code);} }
final class FileConflict : FileProblem { this(string code){super(code);} }
final class FileTooLarge : FileProblem { this(){super("file_too_large");} }

/// Statutory class (German defaults, see docs/files.md); the longest period applies.
enum Retention { none, letter, voucher, books }
struct RetentionYears {
    int letter=6, voucher=8, books=10;
    int of(Retention r) const {
        final switch(r) {
            case Retention.none: return 0;
            case Retention.letter: return letter;
            case Retention.voucher: return voucher;
            case Retention.books: return books;
        }
    }
}

/// A business object type that may own files. Files have no rights of their own.
struct OwnerType { string id, moduleId, read, write; Retention retention; }
immutable OwnerType[] ownerTypes=[
    OwnerType("crm.partner","crm","crm.customers.read","crm.customers.update",Retention.none),
    OwnerType("pim.product","pim","pim.products.read","pim.products.update",Retention.none),
    OwnerType("sales.order","sales","sales.orders.read","sales.orders.create",Retention.letter),
    OwnerType("purchase.order","purchase","purchase.orders.read","purchase.orders.create",Retention.letter)
];
OwnerType ownerType(string id) {
    foreach(t;ownerTypes) if(t.id==id) return t;
    throw new FileInvalid("unknown_owner_type");
}

struct OwnerRecord { bool found; string organization, status; long created; }

struct StoredFile {
    string id, ownerType, ownerId, name, mediaType;
    long size;
    string sha256, key, scan, status="active";
    bool hold;
    string createdBy;
    long created, deleted, revision=1;
    string correction;
}

/// Unix time at which deletion becomes possible; 0 without a period.
/// The period runs from the end of the calendar year of the document.
long retentionEnd(long documentTime, int years) {
    if(years<=0) return 0;
    // The most advanced time zone decides the year, so the result is never too early.
    auto year=SysTime.fromUnixTime(documentTime+14*3600,UTC()).year;
    return SysTime(DateTime(year+years+1,1,1),UTC()).toUnixTime();
}

private string extension(string name) {
    import std.string : lastIndexOf, toLower;
    auto i=name.lastIndexOf('.');
    return i<=0 ? "" : name[i+1..$].toLower;
}

/// Display name only; it is never used as a path.
string cleanName(string raw) {
    import std.string : lastIndexOf, strip;
    import std.uni : isControl;
    import std.utf : validate;
    import std.array : appender;
    try validate(raw); catch(Exception) throw new FileInvalid("invalid_file_name");
    foreach(sep;['/','\\']) { auto i=raw.lastIndexOf(sep); if(i>=0) raw=raw[i+1..$]; }
    auto a=appender!string;
    // Bidirectional controls could disguise the real extension.
    foreach(dchar c;raw) if(!c.isControl && !(c>=0x202A&&c<=0x202E) && !(c>=0x2066&&c<=0x2069) && c!=0x200E && c!=0x200F) a.put(c);
    auto name=a.data.strip;
    if(!name.length || name.length>200 || !extension(name).length) throw new FileInvalid("invalid_file_name");
    return name;
}

/// Detects the type from content and requires a matching extension.
string detectType(string name, const(ubyte)[] head) {
    auto ext=extension(name);
    static immutable ubyte[] png=[0x89,'P','N','G',0x0D,0x0A,0x1A,0x0A], jpg=[0xFF,0xD8,0xFF], zip=['P','K',3,4], pdf=['%','P','D','F','-'];
    if(head.startsWith(pdf) && ext=="pdf") return "application/pdf";
    if(head.startsWith(png) && ext=="png") return "image/png";
    if(head.startsWith(jpg) && (ext=="jpg"||ext=="jpeg")) return "image/jpeg";
    if(head.startsWith(zip) && ext=="docx") return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
    if(head.startsWith(zip) && ext=="xlsx") return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    if(ext=="txt"||ext=="csv") {
        // Encodings other than UTF-8 are common in CSV exports, so only control bytes are refused.
        foreach(b;head) if(b<0x20 && b!='\t' && b!='\r' && b!='\n') throw new FileInvalid("unsupported_file_type");
        return ext=="csv" ? "text/csv" : "text/plain";
    }
    throw new FileInvalid("unsupported_file_type");
}

/// Reason for removing a mistaken upload within the retention period.
string cleanReason(string raw) {
    import std.string : strip;
    import std.uni : isControl;
    import std.utf : validate;
    try validate(raw); catch(Exception) throw new FileInvalid("invalid_reason");
    auto s=raw.strip;
    if(s.length<3 || s.length>500) throw new FileInvalid("invalid_reason");
    foreach(dchar c;s) if(c.isControl) throw new FileInvalid("invalid_reason");
    return s;
}

/// RFC 6266 value with an ASCII fallback.
string contentDisposition(string name) {
    import std.array : appender;
    import std.format : format;
    auto ascii=appender!string, full=appender!string;
    foreach(dchar c;name) ascii.put(c<0x20||c>0x7E||c=='"'||c=='\\'||c=='%' ? '_' : cast(char)c);
    foreach(char c;name) {
        if((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='-'||c=='.'||c=='_') full.put(c);
        else full.put(format("%%%02X",cast(ubyte)c));
    }
    return `attachment; filename="`~ascii.data~`"; filename*=UTF-8''`~full.data;
}

unittest {
    import std.exception : assertThrown;
    long at(int y,int m,int d){return SysTime(DateTime(y,m,d),UTC()).toUnixTime();}
    // Invoice of 10 March 2026, eight years: deletable from 1 January 2035.
    assert(retentionEnd(at(2026,3,10),8)==at(2035,1,1));
    assert(retentionEnd(at(2026,1,1),6)==at(2033,1,1));
    assert(retentionEnd(at(2026,12,31)+23*3600,6)==at(2034,1,1));
    assert(retentionEnd(at(2026,3,10),0)==0);
    assert(cleanName(`C:\temp\Angebot Müller.pdf`)=="Angebot Müller.pdf");
    assert(cleanName("../../etc/a.txt")=="a.txt");
    assert(cleanName("a\r\nb.txt")=="ab.txt");
    assert(cleanName("x\u202Efdp.txt")=="xfdp.txt");
    foreach(bad;["","noextension",".pdf","dir/","\xFF.pdf"]) assertThrown!FileInvalid(cleanName(bad));
    auto pdf=cast(const(ubyte)[])"%PDF-1.7";
    assert(detectType("a.PDF",pdf)=="application/pdf");
    assertThrown!FileInvalid(detectType("a.png",pdf));
    assertThrown!FileInvalid(detectType("a.html",cast(const(ubyte)[])"<html>"));
    assertThrown!FileInvalid(detectType("a.svg",cast(const(ubyte)[])"<svg>"));
    assertThrown!FileInvalid(detectType("a.txt",[0,1,2]));
    assert(contentDisposition("Müller \"1\".pdf")==`attachment; filename="M_ller _1_.pdf"; filename*=UTF-8''M%C3%BCller%20%221%22.pdf`);
    assertThrown!FileInvalid(ownerType("iam.user"));
}
