from pathlib import Path
crm = Path('source/neko/crm/adapters/memory.d').read_text()
assert 'c.name = ' not in crm
assert 'Customer(c.id, "Updated", c.organization, c.kind, c.role, c.revision, c.number, c.status)' in crm
iam = Path('source/neko/iam/adapters/http.d').read_text()
assert 'strings(JSONValue j)' in iam and 'foreach(x;j.array)' in iam
assert 'strings(T)(T j)' not in iam
registry = Path('source/neko/platform/contributions.d').read_text()
assert 'PlatformModuleInfo = ModuleInfo' in registry
assert 'registry.add(PlatformModuleInfo(' in registry
print('RC9 compiler regression: constructor, explicit JSON array and module alias (static) passed')
