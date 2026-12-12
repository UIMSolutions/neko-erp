module neko.iam.application.recovery;
import neko.iam.application.ports : Credentials;
import std.exception : enforce;

// Only the local maintenance adapter can invoke this use case; no HTTP route.
interface SystemAdminRecoveryStore {
    void replaceSystemAdminHash(string hash, string correlation);
}
void recoverSystemAdmin(SystemAdminRecoveryStore store, Credentials crypto, string password) {
    enforce(password.length >= 12 && password.length <= 256, "invalid_password");
    foreach (ch; password) enforce(ch != '\0' && ch != '\r' && ch != '\n', "invalid_password");
    store.replaceSystemAdminHash(crypto.hash(password), crypto.random());
}
