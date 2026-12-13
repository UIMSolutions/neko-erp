module neko.masterusage.ports;
struct UsageEntry { string relation; string field; string count; }
interface MasterUsageStore { UsageEntry[] references(string tenant, string kind, string id); }
