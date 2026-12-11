module neko.platform.adapters.requestjson;
import vibe.http.server : HTTPServerRequest;
import std.json : JSONValue, parseJSON;

// Keep the application HTTP adapters on the Phobos JSON representation.
JSONValue requestJson(HTTPServerRequest req) {
    return parseJSON(req.json.toString());
}
