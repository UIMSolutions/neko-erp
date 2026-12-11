module neko.platform.contributions;
import neko.platform.modules : ModuleRegistry, PlatformModuleInfo = ModuleInfo;
import std.json : JSONValue, parseJSON;
import std.exception : enforce;
import std.algorithm : canFind;
struct Contribution {
    string moduleId, page, permission, de, en, helpDe, helpEn;
}
// Trusted, build-time manifest. No arbitrary executable plugins.
final class ContributionCatalog {
    private Contribution[] entries;
    this(string manifest, ModuleRegistry registry) {
        string[] seen;
        foreach(m; parseJSON(manifest).array) {
            string[] deps;
            foreach(d; m["dependencies"].array) deps ~= d.str;
            registry.add(PlatformModuleInfo(m["id"].str,m["title"].str,deps));
            foreach(c; m["contributions"].array) {
                auto page=c["page"].str;
                enforce(page.length && !seen.canFind(page), "duplicate or empty page");
                seen ~= page;
                entries ~= Contribution(m["id"].str,page,c["permission"].str,c["de"].str,c["en"].str,c["helpDe"].str,c["helpEn"].str);
            }
        }
    }
    Contribution[] list() { return entries.dup; }
}
unittest {
    auto r=new ModuleRegistry;
    auto c=new ContributionCatalog(`[{"id":"core","title":"Core","dependencies":[],"contributions":[{"page":"home","permission":"","de":"Start","en":"Home","helpDe":"Hilfe","helpEn":"Help"}]}]`,r);
    assert(c.list.length==1 && r.list.length==1);
}
