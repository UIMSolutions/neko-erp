module neko.files.filesystem;
import neko.files.model;
import neko.files.ports;
import std.algorithm : all, startsWith;
import std.digest : toHexString, LetterCase;
import std.digest.sha : SHA256;
import std.exception : enforce;
import std.file;
import std.path : buildPath, dirName, baseName;
import std.stdio : File;
import std.string : split;
import std.uuid : randomUUID;

/// Layout: <root>/<tenant>/<xx>/<uuid>. Staging shares the volume, so commit is an atomic rename.
final class FilesystemContent : ContentStore {
    private string root, staging, orphans;
    this(string root) {
        this.root=root; staging=buildPath(root,".staging"); orphans=buildPath(root,".orphans");
        mkdirRecurse(staging);
        // Fail at startup, not at the first upload.
        auto probe=buildPath(staging,randomUUID().toString()); write(probe,"x"); std.file.remove(probe);
    }
    private static bool plain(string s) {
        return s.length && s.length<=64 && s.all!(c=>(c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='-'||c=='_');
    }
    private string path(string key) {
        auto parts=key.split("/");
        enforce(parts.length==3 && parts.all!plain,"invalid_storage_key");
        return buildPath(root,parts[0],parts[1],parts[2]);
    }
    private string stagedPath(string id){enforce(plain(id),"invalid_staging_id");return buildPath(staging,id);}
    Staged stage(ByteSource source,long limit) {
        Staged s; s.id=randomUUID().toString();
        auto p=stagedPath(s.id);
        scope(failure) if(exists(p)) std.file.remove(p);
        auto f=File(p,"wb");
        SHA256 hash; hash.start();
        auto buffer=new ubyte[64*1024];
        ubyte[] head;
        for(;;) {
            auto n=source(buffer);
            if(!n) break;
            s.size+=n;
            if(s.size>limit) throw new FileTooLarge;
            auto part=buffer[0..n];
            hash.put(part);
            if(head.length<4096) head~=part[0..(n<4096-head.length?n:4096-head.length)];
            f.rawWrite(part);
        }
        f.flush(); f.sync(); f.close();
        s.head=head;
        s.sha256=toHexString!(LetterCase.lower)(hash.finish()).idup;
        return s;
    }
    void commit(Staged staged,string key) {
        auto target=path(key);
        enforce(!exists(target),"storage_key_exists");
        mkdirRecurse(dirName(target));
        rename(stagedPath(staged.id),target);
    }
    void discard(Staged staged){auto p=stagedPath(staged.id);if(exists(p))std.file.remove(p);}
    long size(string key){auto p=path(key);return exists(p)&&isFile(p)?cast(long)getSize(p):-1;}
    void read(string key,ByteSink sink) {
        auto f=File(path(key),"rb");
        auto buffer=new ubyte[64*1024];
        for(;;){auto part=f.rawRead(buffer);if(!part.length)break;sink(part);}
    }
    void remove(string key){auto p=path(key);if(exists(p))std.file.remove(p);}
    string[] keysBefore(string tenant,long unixTime) {
        enforce(plain(tenant),"invalid_tenant");
        string[] keys;
        auto dir=buildPath(root,tenant);
        if(!exists(dir)) return keys;
        foreach(e;dirEntries(dir,SpanMode.depth,false))
            if(e.isFile && !e.isSymlink && e.timeLastModified.toUnixTime()<unixTime)
                keys~=tenant~"/"~baseName(dirName(e.name))~"/"~baseName(e.name);
        return keys;
    }
    void quarantine(string key) {
        auto p=path(key);
        auto target=buildPath(orphans,key.split("/")[0]);
        mkdirRecurse(target);
        if(exists(p)) rename(p,buildPath(target,baseName(p)));
    }
    void clearStaging(long unixTime) {
        foreach(e;dirEntries(staging,SpanMode.shallow,false))
            if(e.isFile && e.timeLastModified.toUnixTime()<unixTime) std.file.remove(e.name);
    }
}

unittest {
    import std.exception : assertThrown;
    auto root=buildPath(tempDir(),"neko-files-"~randomUUID().toString());
    scope(exit) rmdirRecurse(root);
    auto store=new FilesystemContent(root);
    ByteSource source(string s) {
        auto rest=cast(const(ubyte)[])s;
        return (ubyte[] b){auto n=rest.length<b.length?rest.length:b.length;if(n>3)n=3;b[0..n]=rest[0..n];rest=rest[n..$];return n;};
    }
    size_t stagedCount(){size_t n;foreach(e;dirEntries(buildPath(root,".staging"),SpanMode.shallow))n++;return n;}
    auto s=store.stage(source("abc"),3);
    assert(s.size==3 && s.head==cast(const(ubyte)[])"abc");
    assert(s.sha256=="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    store.commit(s,"t/ab/one");
    assert(store.size("t/ab/one")==3 && stagedCount()==0);
    string got; store.read("t/ab/one",(const(ubyte)[] d){got~=cast(string)d.idup;}); assert(got=="abc");
    assertThrown!FileTooLarge(store.stage(source("abcd"),3));
    assert(stagedCount()==0);
    foreach(bad;["../x/y","t/../y","t/ab","/etc/passwd","t/ab/.x"]) assertThrown(store.size(bad));
    assert(store.keysBefore("t",long.max)==["t/ab/one"] && !store.keysBefore("t",0).length && !store.keysBefore("other",long.max).length);
    store.quarantine("t/ab/one");
    assert(store.size("t/ab/one")==-1 && exists(buildPath(root,".orphans","t","one")));
    store.remove("t/ab/one");
}
