# RC7 — compiler interface fixes

CI run 132101650904 reported a conflicting Variant symbol and three unimplemented CustomerRepository methods. Use a selective aliased import and ordinary interface overrides with synchronized(this) blocks. The CRM native unit test now calls all methods through the interface and checks stale revision rejection. No SQL or REST changes. Native compilation remains pending.
