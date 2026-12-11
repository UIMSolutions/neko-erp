module neko.preferences.application.ports;
import neko.preferences.domain.model;
interface PreferenceStore {
    Preferences load(string tenant,string user);
    void save(string tenant,string user,Preferences value);
}
