# RC6 – IAM reserved identifier fix

CI run 132074141668 reaches dub test but rejects D keyword scope in IAM. Internal fields and parameters now use accessScope; JSON scope keys and scope(exit) guards remain unchanged. No schema change. Native compilation remains pending.
