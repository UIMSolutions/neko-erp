module neko.files.clamd;
import neko.files.ports;
import vibe.core.net : connectTCP;
import core.time : seconds;
import std.algorithm : endsWith;
import std.bitmanip : nativeToBigEndian;

/// ClamAV daemon over its INSTREAM command.
final class ClamdScanner : MalwareScanner {
    private string host; private ushort port;
    this(string host,ushort port){this.host=host;this.port=port;}
    string scan(void delegate(ByteSink) content) {
        try {
            auto c=connectTCP(host,port,null,0,5.seconds);
            scope(exit) c.close();
            c.readTimeout=60.seconds;
            c.write(cast(const(ubyte)[])"zINSTREAM\0");
            content((const(ubyte)[] data){
                if(!data.length) return;
                c.write(nativeToBigEndian(cast(uint)data.length)[]);
                c.write(data);
            });
            c.write(nativeToBigEndian(0u)[]);
            string reply;
            ubyte[1] b;
            while(reply.length<1024) { c.read(b[]); if(b[0]==0) break; reply~=cast(char)b[0]; }
            return parseReply(reply);
        } catch(Exception) return "failed";
    }
}
private string parseReply(string reply) {
    if(reply=="stream: OK") return "clean";
    if(reply.endsWith(" FOUND")) return "infected";
    return "failed";
}
unittest {
    assert(parseReply("stream: OK")=="clean");
    assert(parseReply("stream: Eicar-Signature FOUND")=="infected");
    assert(parseReply("INSTREAM size limit exceeded. ERROR")=="failed");
    assert(parseReply("")=="failed");
}
