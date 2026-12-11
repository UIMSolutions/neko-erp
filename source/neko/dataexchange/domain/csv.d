module neko.dataexchange.domain.csv;
import std.algorithm : canFind;
import std.string : strip;
class InvalidCsv : Exception { this(){super("invalid_csv");} }
// Strict comma-separated CSV, quoted fields, doubled quotes, LF/CRLF.
string[][] parseCsv(string input) {
    if(input.length>262144 || input.canFind('\0')) throw new InvalidCsv;
    if(input.length>=3 && input[0..3]=="\xEF\xBB\xBF") input=input[3..$];
    string[][] rows; string[] row; char[] field;
    bool quoted, closed, started;
    void finishField(){row~=field.idup;field=null;closed=false;started=false;if(row.length>4)throw new InvalidCsv;}
    void finishRow(){finishField();rows~=row;row=null;if(rows.length>101)throw new InvalidCsv;}
    for(size_t i=0;i<input.length;i++){
        char c=input[i];
        if(quoted){if(c=='"'){if(i+1<input.length&&input[i+1]=='"'){field~='"';i++;}else{quoted=false;closed=true;}}else field~=c;continue;}
        if(c==','){finishField();continue;}
        if(c=='\n'||c=='\r'){if(c=='\r'){if(i+1>=input.length||input[i+1]!='\n')throw new InvalidCsv;i++;}finishRow();continue;}
        if(closed)throw new InvalidCsv;
        if(c=='"'){if(started)throw new InvalidCsv;quoted=true;started=true;}else{field~=c;started=true;}
    }
    if(quoted)throw new InvalidCsv;
    if(started||closed||row.length)finishRow();
    return rows;
}
string csvCell(string value){
    auto trimmed=value.strip;
    if((value.length && (value[0]=='\t'||value[0]=='\r'||value[0]=='\n')) || (trimmed.length && "=+-@".canFind(trimmed[0]))) value="'"~value;
    string result="\"";foreach(char c;value){if(c=='"')result~='"';result~=c;}return result~"\"";
}
unittest {
    import std.exception : assertThrown;
    assert(parseCsv("a,b\r\n\"c,d\",\"x\"\"y\"\n")==[["a","b"],["c,d","x\"y"]]);
    assert(parseCsv("a,\"b\nc\"")==[["a","b\nc"]]);
    assertThrown!InvalidCsv(parseCsv("\"a"));
    assertThrown!InvalidCsv(parseCsv("\"a\"x"));
    assert(csvCell(" =SUM(1)")=="\"' =SUM(1)\"");
    assert(csvCell("a\"b")=="\"a\"\"b\"");
}
