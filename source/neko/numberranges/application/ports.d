module neko.numberranges.application.ports;
// The caller must own the transaction containing the allocation and business write.
interface NumberRange {
    long next(string tenant, string key);
}
