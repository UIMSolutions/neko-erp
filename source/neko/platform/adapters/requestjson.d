module neko.platform.adapters.requestjson;
import vibe.http.server : HTTPServerRequest;
import vibe.http.common : HTTPStatusException;
import std.conv : to;
import std.json : JSONValue, parseJSON;

/// Limit for JSON bodies. The server-wide limit is higher because of file uploads.
enum ulong maxJsonBytes=2UL<<20;

// Keep the application HTTP adapters on the Phobos JSON representation.
JSONValue requestJson(HTTPServerRequest req) {
    // Without a length the smaller limit could not be enforced before reading.
    auto length=req.headers.get("Content-Length","");
    if(!length.length) throw new HTTPStatusException(411);
    ulong size;
    try size=to!ulong(length); catch(Exception) throw new HTTPStatusException(400);
    if(size>maxJsonBytes) throw new HTTPStatusException(413);
    return parseJSON(req.json.toString());
}
