module neko.platform.modules;
import std.exception : enforce;
struct ModuleInfo { string id; string title; string[] dependencies; }
final class ModuleRegistry {
    private ModuleInfo[] entries;
    void add(ModuleInfo info) {
        enforce(info.id.length > 0, "Empty module ID");
        foreach (entry; entries) enforce(entry.id != info.id, "Duplicate module");
        foreach (dep; info.dependencies) {
            bool found;
            foreach (entry; entries) if (entry.id == dep) found = true;
            enforce(found, "Missing dependency: " ~ dep);
        }
        entries ~= info;
    }
    ModuleInfo[] list() { return entries.dup; }
}
unittest {
    import std.exception : assertThrown;
    auto r = new ModuleRegistry;
    r.add(ModuleInfo("core", "Core"));
    r.add(ModuleInfo("crm", "CRM", ["core"]));
    assert(r.list.length == 2);
    assertThrown(r.add(ModuleInfo("crm", "Duplicate")));
    assertThrown(r.add(ModuleInfo("sales", "Sales", ["missing"])));
}

// Manifest metadata is independent of the web framework.
struct ModuleManifest {
    string id, revision, titleKey;
    string[] dependencies, permissions, navigationKeys, helpKeys, eventTypes;
}
