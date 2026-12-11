module neko.iam.adapters.crypto;
import neko.iam.application.ports;
import std.exception : enforce;
import std.string : fromStringz,toStringz;
extern(C) {
 int sodium_init();
 void randombytes_buf(void*,size_t);
 int crypto_pwhash_str_alg(char*,const char*,ulong,ulong,size_t,int);
 int crypto_pwhash_str_verify(const char*,const char*,ulong);
}
final class ArgonCredentials : Credentials {
 this(){enforce(sodium_init()>=0,"crypto_init_failed");}
 string random(){ubyte[32] b;randombytes_buf(b.ptr,b.length);immutable hex="0123456789abcdef";char[64] outbuf;foreach(i,v;b){outbuf[2*i]=hex[v>>4];outbuf[2*i+1]=hex[v&15];}return outbuf.idup;}
 string hash(string password){char[128] buf;enforce(crypto_pwhash_str_alg(buf.ptr,password.ptr,password.length,3,64*1024*1024,2)==0,"hash_failed");return fromStringz(buf.ptr).idup;}
 bool verify(string encoded,string password){return crypto_pwhash_str_verify(toStringz(encoded),password.ptr,password.length)==0;}
}
