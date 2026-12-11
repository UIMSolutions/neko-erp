# RC2 CI fix 2
GitHub run 48725471202 reached dub test and failed parsing reserved D identifier `version`. Rename internal identifiers to `revision` across D source, retaining SQL and JSON names. Portable regression suite passed. Native compilation must be rerun in CI; subsequent errors may remain. Schema 040 and vibe.d 0.10.7 unchanged.
