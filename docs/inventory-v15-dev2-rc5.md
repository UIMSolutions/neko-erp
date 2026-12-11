# RC5 – D compiler identifier fix

CI run logs_132063678077: PostgreSQL startup and dependency verification passed; `dub test --compiler=ldc2` failed on reserved D identifier `version` in CRM. Renamed 240 code tokens in 73 D files to `revision`, including the Customer property. Quoted SQL/JSON literals and comments retained. Schema 040 and vibe.d 0.10.7 unchanged. No conditional compilation directives using version were present in RC4. The lexical regression guard is not a compiler and requires review if conditional compilation is added.

Run the GitHub workflow again. Native compilation and integration remain unverified locally.
