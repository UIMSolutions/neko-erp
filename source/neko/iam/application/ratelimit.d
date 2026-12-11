module neko.iam.application.ratelimit;

// Fixed-window, bounded, single-process attempt limiter. No password or token keys.
final class LoginLimiter {
    private struct Bucket { long start; uint count; }
    private Bucket global;
    private Bucket[string] accounts;
    private enum window = 60;
    private enum capacity = 4096;
    bool admit(string tenant, string user, long now) {
        if(tenant.length > 64 || user.length > 64) return false;
        if(now-global.start >= window) global=Bucket(now,0);
        if(global.count >= 60) return false;
        ++global.count;
        auto key=tenant~"\x00"~user;
        auto b=key in accounts;
        if(b is null) {
            if(accounts.length>=capacity) {
                foreach(k;accounts.keys) if(now-accounts[k].start>=window) accounts.remove(k);
                if(accounts.length>=capacity) return false;
            }
            accounts[key]=Bucket(now,0);
            b=key in accounts;
        }
        if(now-b.start>=window) *b=Bucket(now,0);
        if(b.count>=5) return false;
        ++b.count;
        return true;
    }
}
unittest {
    auto l=new LoginLimiter;
    foreach(i;0..5) assert(l.admit("a","u",100));
    assert(!l.admit("a","u",100));
    assert(l.admit("b","u",100));
    assert(l.admit("a","u",160));
    auto g=new LoginLimiter;
    import std.conv : to;
    foreach(i;0..60) assert(g.admit("a",to!string(i),100));
    assert(!g.admit("a","fresh",100));
    assert(g.admit("a","fresh",160));
}
