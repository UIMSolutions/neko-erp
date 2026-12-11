module neko.platform.adapters.securityheaders;
import vibe.vibe;
void securityHeaders(HTTPServerResponse res) {
    res.headers["X-Content-Type-Options"]="nosniff";
    res.headers["X-Frame-Options"]="DENY";
    res.headers["Referrer-Policy"]="no-referrer";
    res.headers["Permissions-Policy"]="camera=(), microphone=(), geolocation=()";
    res.headers["Content-Security-Policy"]="default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net; font-src 'self' https://cdn.jsdelivr.net data:; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'";
    res.headers["Cache-Control"]="no-store";
}
