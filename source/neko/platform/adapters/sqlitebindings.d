module neko.platform.adapters.sqlitebindings;
extern(C) {
 struct sqlite3; struct sqlite3_stmt;
 int sqlite3_open(const char*,sqlite3**); int sqlite3_close(sqlite3*);
 int sqlite3_prepare_v2(sqlite3*,const char*,int,sqlite3_stmt**,const char**);
 int sqlite3_bind_text(sqlite3_stmt*,int,const char*,int,void function(void*) nothrow);
 int sqlite3_step(sqlite3_stmt*); int sqlite3_finalize(sqlite3_stmt*);
 const(ubyte)* sqlite3_column_text(sqlite3_stmt*,int);
}
