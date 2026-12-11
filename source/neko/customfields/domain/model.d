module neko.customfields.domain.model;
import std.algorithm : canFind;
import std.conv : to;
class InvalidField : Exception { this(){super("invalid_field");} }
struct FieldDefinition {
    string key, kind, de, en;
    void validate() const {
        if(!key.length||key.length>64||!de.length||de.length>120||!en.length||en.length>120||!["text","integer","boolean"].canFind(kind)) throw new InvalidField;
        foreach(c;key) if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_')) throw new InvalidField;
    }
}
struct FieldValue { string key,kind,value; long revision; }
void validateValue(FieldValue v){
    if(v.revision<0||v.revision==long.max||v.value.length>1000) throw new InvalidField;
    if(v.kind=="boolean"){if(v.value!="true"&&v.value!="false") throw new InvalidField;}
    else if(v.kind=="integer"){
        try {if(to!string(to!long(v.value))!=v.value) throw new InvalidField;} catch(Exception){throw new InvalidField;}
    } else if(v.kind!="text") throw new InvalidField;
}
unittest {validateValue(FieldValue("x","integer","-42",0));validateValue(FieldValue("x","boolean","true",0));bool bad;try{validateValue(FieldValue("x","integer","1.5",0));}catch(InvalidField){bad=true;}assert(bad);}
