module neko.files.ports;
import neko.files.model;

/// Fills the buffer and returns the byte count; 0 ends the stream.
alias ByteSource=size_t delegate(ubyte[] buffer);
alias ByteSink=void delegate(const(ubyte)[] data);

struct Staged { string id, sha256; long size; const(ubyte)[] head; }

interface ContentStore {
    /// Throws FileTooLarge beyond the limit; nothing remains staged after a failure.
    Staged stage(ByteSource source,long limit);
    void commit(Staged staged,string key);
    void discard(Staged staged);
    /// Size in bytes, or -1 when missing.
    long size(string key);
    void read(string key,ByteSink sink);
    void remove(string key);
    /// Keys of one tenant last written before the given time.
    string[] keysBefore(string tenant,long unixTime);
    /// Moves content without metadata aside instead of destroying it.
    void quarantine(string key);
    void clearStaging(long unixTime);
}

interface FileStore {
    OwnerRecord owner(string tenant,OwnerType type,string id);
    StoredFile[] list(string tenant,string ownerType,string ownerId);
    StoredFile find(string tenant,string id);
    long used(string tenant);
    void insert(string tenant,StoredFile file,OwnerType type,string organization,long quota,string correlation);
    bool setDeleted(string tenant,StoredFile file,bool deleted,long now,string correction,string actor,string correlation);
    bool setHold(string tenant,StoredFile file,bool hold,string actor,string correlation);
    void recordDownload(string tenant,StoredFile file,string actor,string correlation);
    StoredFile[] purgeable(string tenant,long deletedBefore);
    bool startPurge(string tenant,StoredFile file);
    void finishPurge(string tenant,StoredFile file);
    StoredFile[] unscanned(string tenant);
    void setScan(string tenant,StoredFile file,string result);
    bool knownKey(string tenant,string key);
}

interface MalwareScanner {
    /// Returns clean, infected or failed; never throws.
    string scan(void delegate(ByteSink) content);
}
