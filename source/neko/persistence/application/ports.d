module neko.persistence.application.ports;

// A transaction callback must be synchronous and must not yield or perform HTTP I/O.
interface UnitOfWork {
    void transaction(void delegate() work);
}
