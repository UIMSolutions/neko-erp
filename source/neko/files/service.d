module neko.files.service;
import neko.files.model;
import neko.files.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
import neko.iam.application.ports : Credentials;

struct FileSettings {
    long maxBytes=25L<<20, quotaBytes=10L<<30;
    int restoreDays=30;
    /// Mistaken uploads may be deleted despite a retention period; 0 disables this.
    int correctionHours=24;
    bool allowUnscanned;
    RetentionYears retention;
}
struct FileList { StoredFile[] items; bool canWrite, canHold; long retainedUntil; }
struct Download { StoredFile file; string tenant, actor; }

final class FileService {
    private struct Ticket { string token, file; long expires; }
    private FileStore store;
    private ContentStore content;
    private MalwareScanner scanner;
    private AuthorizationPort access;
    private ModuleAccess modules;
    private IdGenerator ids;
    private Credentials credentials;
    private long delegate() clock;
    private Ticket[string] tickets;
    const FileSettings settings;

    this(FileStore store,ContentStore content,MalwareScanner scanner,AuthorizationPort access,ModuleAccess modules,IdGenerator ids,Credentials credentials,FileSettings settings,long delegate() clock) {
        this.store=store;this.content=content;this.scanner=scanner;this.access=access;this.modules=modules;this.ids=ids;this.credentials=credentials;this.settings=settings;this.clock=clock;
    }

    private struct Owner { OwnerType type; OwnerRecord record; Resource resource; AccessFilter read; }

    /// Read access to the owner. An invisible owner looks exactly like a missing one.
    private Owner visible(string token,string typeId,string id) {
        Owner o; o.type=ownerType(typeId);
        if(!id.length || id.length>64) throw new FileNotFound;
        o.read=access.filter(token,o.type.read);
        if(!o.read.granted || !o.read.tenant.length || !modules.enabled(o.read.tenant,o.type.moduleId)) throw new FileForbidden;
        o.record=store.owner(o.read.tenant,o.type,id);
        o.resource=Resource(o.read.tenant,o.record.organization,id);
        if(!o.record.found || !o.read.allows(o.resource)) throw new FileNotFound;
        return o;
    }
    private bool mayWrite(string token,Owner o) {
        return o.record.status!="archived" && access.filter(token,o.type.write).allows(o.resource);
    }
    private bool mayHold(string token,Owner o) { return access.filter(token,"files.hold.manage").allows(o.resource); }
    private Owner writable(string token,string typeId,string id) {
        auto o=visible(token,typeId,id);
        if(!mayWrite(token,o)) throw new FileForbidden;
        return o;
    }
    private StoredFile file(string token,string id) {
        // Any catalogue permission yields the tenant of the session, granted or not.
        auto tenant=access.filter(token,ownerTypes[0].read).tenant;
        if(!tenant.length || !id.length || id.length>64) throw new FileNotFound;
        auto f=store.find(tenant,id);
        if(!f.id.length || f.status=="purging") throw new FileNotFound;
        return f;
    }
    /// No permission on the owner type must not reveal that the file exists.
    private Owner ownerOf(string token,StoredFile f) {
        try return visible(token,f.ownerType,f.ownerId);
        catch(FileForbidden) throw new FileNotFound;
    }
    private long retainedUntil(Owner o) { return retentionEnd(o.record.created,settings.retention.of(o.type.retention)); }

    FileList list(string token,string typeId,string ownerId) {
        auto o=visible(token,typeId,ownerId);
        FileList r;
        r.canWrite=mayWrite(token,o); r.canHold=mayHold(token,o); r.retainedUntil=retainedUntil(o);
        // Deleted files are shown only to those who could restore or hold them.
        foreach(f;store.list(o.read.tenant,typeId,ownerId))
            if(f.status=="active" || (f.status=="deleted" && (r.canWrite||r.canHold))) r.items~=f;
        return r;
    }

    /// Everything that can be refused is checked before the first body byte is read.
    void precheck(string token,string typeId,string ownerId,string name,long length) {
        auto o=writable(token,typeId,ownerId);
        cleanName(name);
        if(length<=0) throw new FileInvalid("empty_file");
        if(length>settings.maxBytes) throw new FileTooLarge;
        if(store.used(o.read.tenant)+length>settings.quotaBytes) throw new FileConflict("quota_exceeded");
    }

    StoredFile upload(string token,string typeId,string ownerId,string rawName,long length,ByteSource source,string correlation) {
        precheck(token,typeId,ownerId,rawName,length);
        StoredFile f;
        f.name=cleanName(rawName); f.ownerType=typeId; f.ownerId=ownerId;
        auto staged=content.stage(source,settings.maxBytes);
        bool committed, inserting;
        scope(failure) {
            if(!committed) content.discard(staged);
            else if(!inserting) content.remove(f.key);
        }
        if(!staged.size) throw new FileInvalid("empty_file");
        if(staged.size!=length) throw new FileInvalid("incomplete_upload");
        f.mediaType=detectType(f.name,staged.head);
        f.size=staged.size; f.sha256=staged.sha256;
        // The transfer may have taken long: decide again with current rights.
        auto o=writable(token,typeId,ownerId);
        f.id=ids.next();
        f.key=o.read.tenant~"/"~f.id[0..2]~"/"~f.id;
        content.commit(staged,f.key); committed=true;
        f.scan=scan(f.key);
        if(f.scan=="infected") throw new FileInvalid("file_infected");
        o=writable(token,typeId,ownerId);
        f.createdBy=o.read.actor; f.created=clock();
        inserting=true;
        try store.insert(o.read.tenant,f,o.type,o.record.organization,settings.quotaBytes,correlation);
        catch(FileProblem e) { content.remove(f.key); throw e; }
        // Other failures may hide a successful commit; the sweep handles leftover content.
        return f;
    }
    private string scan(string key) {
        if(scanner is null) return "not_scanned";
        return scanner.scan((ByteSink sink){content.read(key,sink);});
    }

    bool downloadable(StoredFile f) const {
        return f.status=="active" && (f.scan=="clean" || (f.scan=="not_scanned" && settings.allowUnscanned));
    }

    /// Browser downloads cannot send the Authorization header, so they redeem a short-lived ticket.
    string ticket(string token,string id) {
        auto f=file(token,id); ownerOf(token,f);
        if(f.status!="active") throw new FileNotFound;
        if(!downloadable(f)) throw new FileConflict("file_not_released");
        auto now=clock();
        foreach(k;tickets.keys) if(tickets[k].expires<=now) tickets.remove(k);
        if(tickets.length>=4096) throw new FileConflict("too_many_downloads");
        auto t=credentials.random();
        tickets[t]=Ticket(token,id,now+60);
        return t;
    }
    /// Single use. Rights are evaluated again with the session that requested the ticket.
    Download redeem(string ticketId,string correlation) {
        auto p=ticketId in tickets;
        if(p is null) throw new FileNotFound;
        auto t=*p; tickets.remove(ticketId);
        if(t.expires<=clock()) throw new FileNotFound;
        auto f=file(t.token,t.file); auto o=ownerOf(t.token,f);
        if(!downloadable(f)) throw new FileNotFound;
        if(content.size(f.key)!=f.size) throw new Exception("file_content_missing");
        store.recordDownload(o.read.tenant,f,o.read.actor,correlation);
        return Download(f,o.read.tenant,o.read.actor);
    }
    void stream(Download d,ByteSink sink) { content.read(d.file.key,sink); }

    /// Within the period only the correction window permits deletion, and never under legal hold.
    bool correctable(StoredFile f,long retainedUntil) {
        auto now=clock();
        return f.status=="active" && !f.hold && retainedUntil>now && now<f.created+settings.correctionHours*3600L;
    }
    void setDeleted(string token,string id,long revision,bool deleted,string correlation,string reason="") {
        auto f=file(token,id); auto o=ownerOf(token,f);
        if(!mayWrite(token,o)) throw new FileForbidden;
        if(f.revision!=revision || f.status!=(deleted?"active":"deleted")) throw new FileConflict("version_conflict");
        string correction;
        if(deleted) {
            if(f.hold) throw new FileConflict("legal_hold");
            auto until=retainedUntil(o);
            if(until>clock()) {
                if(!correctable(f,until)) throw new FileConflict("retention_period");
                if(!reason.length) throw new FileInvalid("reason_required");
                correction=cleanReason(reason);
            }
        }
        if(!store.setDeleted(o.read.tenant,f,deleted,deleted?clock():0,correction,o.read.actor,correlation)) throw new FileConflict("version_conflict");
    }
    void setHold(string token,string id,long revision,bool hold,string correlation) {
        auto f=file(token,id); auto o=ownerOf(token,f);
        if(!mayHold(token,o)) throw new FileForbidden;
        if(f.revision!=revision || f.hold==hold || !store.setHold(o.read.tenant,f,hold,o.read.actor,correlation)) throw new FileConflict("version_conflict");
    }

    /// Purges expired deletions and retries scans. Safe to repeat after an interruption.
    void maintain(string tenant) {
        foreach(f;store.purgeable(tenant,clock()-settings.restoreDays*86400L)) {
            auto type=ownerType(f.ownerType);
            auto r=store.owner(tenant,type,f.ownerId);
            if(f.hold || !r.found) continue;
            if(!f.correction.length && retentionEnd(r.created,settings.retention.of(type.retention))>clock()) continue;
            if(f.status!="purging" && !store.startPurge(tenant,f)) continue;
            content.remove(f.key);
            store.finishPurge(tenant,f);
        }
        if(scanner !is null) foreach(f;store.unscanned(tenant)) {
            auto result=scan(f.key);
            if(result!=f.scan) store.setScan(tenant,f,result);
        }
    }
    /// Content without metadata after 24 hours is moved aside, never destroyed:
    /// a wrong or restored database must not be able to erase the store.
    void sweep(string tenant) {
        auto limit=clock()-86400;
        content.clearStaging(limit);
        foreach(k;content.keysBefore(tenant,limit)) if(!store.knownKey(tenant,k)) content.quarantine(k);
    }
}

unittest {
    import std.exception : assertThrown, collectExceptionMsg;
    final class FakeAccess : AuthorizationPort {
        string[] granted; string tenant="t"; string[] organizations=["sales"];
        AccessFilter filter(string token,string permission) {
            import std.algorithm : canFind;
            if(token!="user") return AccessFilter.init;
            AccessFilter f; f.tenant=tenant; f.permission=permission; f.granted=granted.canFind(permission); f.actor="u";
            if(f.granted) f.organizations=organizations.dup;
            return f;
        }
    }
    final class FakeFiles : FileStore {
        StoredFile[string] files; OwnerRecord[string] owners; int downloads;
        OwnerRecord owner(string t,OwnerType type,string id){auto p=t~type.id~id in owners;return p is null?OwnerRecord.init:*p;}
        private StoredFile[] all(bool delegate(StoredFile) test){StoredFile[] r;foreach(f;files)if(test(f))r~=f;return r;}
        StoredFile[] list(string t,string ot,string oi){return all(f=>f.ownerType==ot&&f.ownerId==oi);}
        StoredFile find(string t,string id){return t=="t"?files.get(id,StoredFile.init):StoredFile.init;}
        long used(string t){long n;foreach(f;files)n+=f.size;return n;}
        void insert(string t,StoredFile f,OwnerType type,string org,long quota,string c){if(used(t)+f.size>quota)throw new FileConflict("quota_exceeded");files[f.id]=f;}
        private bool change(StoredFile f,void delegate(ref StoredFile) d){auto p=f.id in files;if(p is null||p.revision!=f.revision)return false;d(*p);p.revision++;return true;}
        bool setDeleted(string t,StoredFile f,bool del,long now,string why,string a,string c){return change(f,(ref x){x.status=del?"deleted":"active";x.deleted=now;x.correction=why;});}
        bool setHold(string t,StoredFile f,bool h,string a,string c){return change(f,(ref x){x.hold=h;});}
        void recordDownload(string t,StoredFile f,string a,string c){downloads++;}
        StoredFile[] purgeable(string t,long before){return all(f=>f.status=="purging"||(f.status=="deleted"&&f.deleted<before));}
        bool startPurge(string t,StoredFile f){return change(f,(ref x){x.status="purging";});}
        void finishPurge(string t,StoredFile f){files.remove(f.id);}
        StoredFile[] unscanned(string t){return all(f=>f.scan=="failed"||f.scan=="not_scanned");}
        void setScan(string t,StoredFile f,string r){change(f,(ref x){x.scan=r;});}
        bool knownKey(string t,string key){foreach(f;files)if(f.key==key)return true;return false;}
    }
    final class FakeContent : ContentStore {
        ubyte[][string] data, staged; string[] quarantined;
        Staged stage(ByteSource source,long limit){ubyte[] b;auto buf=new ubyte[4];for(;;){auto n=source(buf);if(!n)break;b~=buf[0..n];if(b.length>limit)throw new FileTooLarge;}staged["s"]=b;return Staged("s","0",b.length,b);}
        void commit(Staged s,string key){data[key]=staged["s"];staged.remove("s");}
        void discard(Staged s){staged.remove(s.id);}
        long size(string key){auto p=key in data;return p is null?-1:p.length;}
        void read(string key,ByteSink sink){sink(data[key]);}
        void remove(string key){data.remove(key);}
        string[] keysBefore(string t,long time){return data.keys;}
        void quarantine(string key){quarantined~=key;data.remove(key);}
        void clearStaging(long time){}
    }
    final class FakeScanner : MalwareScanner { string result="clean"; string scan(void delegate(ByteSink) c){c((const(ubyte)[] d){});return result;} }
    final class FakeSecret : Credentials { int n; string random(){import std.conv : to;return "ticket"~to!string(++n);} string hash(string p){return p;} bool verify(string e,string p){return e==p;} }
    final class FakeIds : IdGenerator { int n; string next(){import std.conv : to;return "file"~to!string(++n);} }
    long now=1_770_000_000; // February 2026
    auto access=new FakeAccess, files=new FakeFiles, content=new FakeContent, scanner=new FakeScanner;
    FileSettings settings; settings.maxBytes=10; settings.quotaBytes=12;
    auto svc=new FileService(files,content,scanner,access,new AlwaysEnabled,new FakeIds,new FakeSecret,settings,()=>now);
    files.owners["tcrm.partnerp"]=OwnerRecord(true,"sales","active");
    files.owners["tcrm.partnerforeign"]=OwnerRecord(true,"finance","active");
    files.owners["tcrm.partnerold"]=OwnerRecord(true,"sales","archived");
    files.owners["tsales.ordero"]=OwnerRecord(true,"sales","released",now);
    int reads;
    ByteSource src(string s,void delegate() atEnd=null){auto rest=cast(const(ubyte)[])s;return (ubyte[] b){reads++;auto n=rest.length<b.length?rest.length:b.length;b[0..n]=rest[0..n];rest=rest[n..$];if(!n&&atEnd !is null)atEnd();return n;};}
    StoredFile up(string type,string id,string text,string name="a.txt"){return svc.upload("user",type,id,name,text.length,src(text),"c");}

    // Refused before the body is read; missing and invisible owners look alike.
    assertThrown!FileForbidden(up("crm.partner","p","abc"));
    access.granted=["crm.customers.read"];
    assertThrown!FileForbidden(up("crm.partner","p","abc"));
    assertThrown!FileNotFound(up("crm.partner","foreign","abc"));
    assertThrown!FileNotFound(up("crm.partner","missing","abc"));
    access.granted~="crm.customers.update";
    assertThrown!FileForbidden(up("crm.partner","old","abc"));
    assertThrown!FileTooLarge(up("crm.partner","p","0123456789x"));
    assert(reads==0);

    auto f=up("crm.partner","p","hello");
    assert(f.scan=="clean" && content.data.length==1);
    assert(collectExceptionMsg(up("crm.partner","p","12345678"))=="quota_exceeded");
    // Rights withdrawn during the transfer: nothing remains.
    assertThrown!FileForbidden(svc.upload("user","crm.partner","p","b.txt",3,src("abc",{access.granted=["crm.customers.read"];}),"c"));
    assert(content.data.length==1 && !content.staged.length);
    access.granted=["crm.customers.read","crm.customers.update"];
    // Wrong content, short body and malware leave nothing behind either.
    assertThrown!FileInvalid(up("crm.partner","p","abc","a.pdf"));
    assertThrown!FileInvalid(svc.upload("user","crm.partner","p","b.txt",5,src("abc"),"c"));
    scanner.result="infected"; assertThrown!FileInvalid(up("crm.partner","p","abc"));
    assert(content.data.length==1 && !content.staged.length && files.files.length==1);

    // Tickets: single use, expiry, rights re-evaluated.
    auto t=svc.ticket("user",f.id); assert(svc.redeem(t,"c").file.id==f.id && files.downloads==1);
    assertThrown!FileNotFound(svc.redeem(t,"c"));
    t=svc.ticket("user",f.id); now+=61; assertThrown!FileNotFound(svc.redeem(t,"c"));
    t=svc.ticket("user",f.id); access.granted=[]; assertThrown!FileNotFound(svc.redeem(t,"c"));
    assertThrown!FileNotFound(svc.ticket("user",f.id));
    access.granted=["crm.customers.read","crm.customers.update"];
    assert(files.downloads==1);

    // Unscanned files stay blocked until a scan succeeds.
    scanner.result="failed"; auto g=up("crm.partner","p","abc");
    assert(collectExceptionMsg(svc.ticket("user",g.id))=="file_not_released");
    scanner.result="clean"; svc.maintain("t"); svc.ticket("user",g.id);

    // Legal hold blocks deletion; it needs its own right.
    assertThrown!FileForbidden(svc.setHold("user",f.id,1,true,"c"));
    access.granted~="files.hold.manage"; svc.setHold("user",f.id,1,true,"c");
    assert(collectExceptionMsg(svc.setDeleted("user",f.id,2,true,"c"))=="legal_hold");
    svc.setHold("user",f.id,2,false,"c");
    assertThrown!FileConflict(svc.setDeleted("user",f.id,2,true,"c"));
    svc.setDeleted("user",f.id,3,true,"c");
    assertThrown!FileNotFound(svc.ticket("user",f.id));
    svc.setDeleted("user",f.id,4,false,"c"); svc.setDeleted("user",f.id,5,true,"c");
    now+=30*86400; svc.maintain("t"); assert(f.id in files.files);
    now+=1; svc.maintain("t"); assert(f.id !in files.files && f.key !in content.data);

    // Statutory period of an order document.
    access.granted=["sales.orders.read","sales.orders.create"];
    auto h=up("sales.order","o","abc");
    // Correction window: reason required, hold wins, restoring ends the correction.
    assert(collectExceptionMsg(svc.setDeleted("user",h.id,1,true,"c"))=="reason_required");
    foreach(bad;["  ","ab","a\nbcd"]) assert(collectExceptionMsg(svc.setDeleted("user",h.id,1,true,"c",bad))=="invalid_reason");
    auto wrong=up("sales.order","o","abc");
    svc.setDeleted("user",wrong.id,1,true,"c"," wrong order "); assert(files.files[wrong.id].correction=="wrong order");
    svc.setDeleted("user",wrong.id,2,false,"c"); assert(!files.files[wrong.id].correction.length);
    svc.setDeleted("user",wrong.id,3,true,"c","wrong order");
    access.granted~="files.hold.manage"; svc.setHold("user",h.id,1,true,"c");
    assert(collectExceptionMsg(svc.setDeleted("user",h.id,2,true,"c","wrong order"))=="legal_hold");
    svc.setHold("user",h.id,2,false,"c");
    now+=24*3600;
    assert(collectExceptionMsg(svc.setDeleted("user",h.id,3,true,"c","wrong order"))=="retention_period");
    now+=30*86400; svc.maintain("t"); assert(wrong.id !in files.files && h.id in files.files);
    assert(svc.list("user","sales.order","o").retainedUntil==1_988_150_400); // 1 January 2033
    now=1_988_150_400; svc.setDeleted("user",h.id,3,true,"c");

    // Unknown content is moved aside, known content is untouched.
    content.data["t/xx/orphan"]=[1]; svc.sweep("t");
    assert(content.quarantined==["t/xx/orphan"] && h.key in content.data);
}
