module neko.files.http;
import neko.platform.adapters.requestjson : requestJson;
import vibe.vibe;
import neko.files.model;
import neko.files.service;
import neko.iam.application.service;
import neko.iam.adapters.http : token,send;
import neko.audit.application.service;
import neko.audit.adapters.http : audited;
import std.json : JSONValue;
import std.conv : to;

private JSONValue dto(FileService svc,StoredFile f,long retainedUntil=0) {
    return JSONValue(["id":JSONValue(f.id),"name":JSONValue(f.name),"mediaType":JSONValue(f.mediaType),"size":JSONValue(f.size),"sha256":JSONValue(f.sha256),
        "scan":JSONValue(f.scan),"status":JSONValue(f.status),"hold":JSONValue(f.hold),"createdBy":JSONValue(f.createdBy),"created":JSONValue(f.created),
        "version":JSONValue(f.revision),"downloadable":JSONValue(svc.downloadable(f)),"correctable":JSONValue(svc.correctable(f,retainedUntil))]);
}
private void fail(HTTPServerResponse res,string code,int status){send(res,JSONValue(["error":code]),status);}
private void guarded(IdentityService iam,FileService svc,HTTPServerRequest req,HTTPServerResponse res,void delegate(string) work) {
    auto k=token(req);
    if(!iam.principal(k).length){fail(res,"unauthorized",401);return;}
    if(svc is null){fail(res,"postgres_required",409);return;}
    try work(k);
    catch(FileNotFound e){fail(res,e.msg,404);}
    catch(FileForbidden e){fail(res,e.msg,403);}
    catch(FileTooLarge e){fail(res,e.msg,413);}
    catch(FileInvalid e){fail(res,e.msg,422);}
    catch(FileConflict e){fail(res,e.msg,409);}
}
private JSONValue body(HTTPServerRequest req){try return requestJson(req);catch(Exception)throw new FileInvalid("invalid_request");}
private T field(T)(JSONValue j,string key){try return j[key].get!T;catch(Exception)throw new FileInvalid("invalid_request");}

void registerFiles(URLRouter router,IdentityService iam,AuditService audit,FileService svc) {
    audited(router,iam,audit,"GET","/api/v1/files",(HTTPServerRequest req, HTTPServerResponse res) {
        guarded(iam,svc,req,res,(string k){
            auto l=svc.list(k,req.query.get("ownerType",""),req.query.get("ownerId",""));
            JSONValue[] items; foreach(f;l.items) items~=dto(svc,f,l.retainedUntil);
            send(res,JSONValue(["items":JSONValue(items),"canWrite":JSONValue(l.canWrite),"canHold":JSONValue(l.canHold),"retainedUntil":JSONValue(l.retainedUntil),"maxBytes":JSONValue(svc.settings.maxBytes)]));
        });
    });
    // The body is the file itself. Never access the parsed form, file or JSON properties here: they consume it.
    audited(router,iam,audit,"POST","/api/v1/files",(HTTPServerRequest req, HTTPServerResponse res) {
        guarded(iam,svc,req,res,(string k){
            long length;
            auto header=req.headers.get("Content-Length","");
            if(!header.length){fail(res,"length_required",411);return;}
            try length=to!long(header); catch(Exception) throw new FileInvalid("invalid_request");
            auto reader=req.bodyReader;
            auto f=svc.upload(k,req.query.get("ownerType",""),req.query.get("ownerId",""),req.query.get("name",""),length,(ubyte[] buffer){
                if(reader.empty) return size_t(0);
                auto n=reader.leastSize; if(n>buffer.length) n=buffer.length;
                reader.read(buffer[0..cast(size_t)n]);
                return cast(size_t)n;
            },res.headers.get("X-Request-ID",""));
            send(res,dto(svc,f),201);
        });
    });
    audited(router,iam,audit,"POST","/api/v1/files/ticket",(HTTPServerRequest req, HTTPServerResponse res) {
        guarded(iam,svc,req,res,(string k){send(res,JSONValue(["ticket":svc.ticket(k,field!string(body(req),"id"))]));});
    });
    // Authenticated by the ticket alone; the audit entry of the service names the user.
    audited(router,iam,audit,"GET","/api/v1/files/content",(HTTPServerRequest req, HTTPServerResponse res) {
        if(svc is null){fail(res,"postgres_required",409);return;}
        Download d;
        try d=svc.redeem(req.query.get("ticket",""),res.headers.get("X-Request-ID",""));
        catch(FileProblem){fail(res,"file_not_found",404);return;}
        res.headers["Content-Type"]=d.file.mediaType;
        res.headers["Content-Disposition"]=contentDisposition(d.file.name);
        res.headers["Content-Length"]=to!string(d.file.size);
        res.headers["Content-Security-Policy"]="sandbox; default-src 'none'";
        res.headers["Cache-Control"]="private, no-store";
        svc.stream(d,(const(ubyte)[] data){res.bodyWriter.write(data);});
    });
    foreach(deleted;[true,false]) (bool deleted) {
        audited(router,iam,audit,"POST",deleted?"/api/v1/files/delete":"/api/v1/files/restore",(HTTPServerRequest req, HTTPServerResponse res) {
            guarded(iam,svc,req,res,(string k){auto j=body(req);svc.setDeleted(k,field!string(j,"id"),field!long(j,"version"),deleted,res.headers.get("X-Request-ID",""),"reason" in j?field!string(j,"reason"):"");send(res,JSONValue(["ok":true]));});
        });
    }(deleted);
    audited(router,iam,audit,"POST","/api/v1/files/hold",(HTTPServerRequest req, HTTPServerResponse res) {
        guarded(iam,svc,req,res,(string k){auto j=body(req);svc.setHold(k,field!string(j,"id"),field!long(j,"version"),field!bool(j,"hold"),res.headers.get("X-Request-ID",""));send(res,JSONValue(["ok":true]));});
    });
}
