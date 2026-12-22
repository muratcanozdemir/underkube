"""Edge-triggered and level-triggered control, when an event is lost."""


class World:
    """Some replicas, which die, and a channel of events, which loses some."""

    def __init__(self):
        self.running, self.events, self._next = set(), [], 0

    def start(self):
        self._next += 1
        self.running.add(self._next)

    def stop(self):
        self.running.remove(max(self.running))

    def crash(self, delivered=True):
        self.stop()
        if delivered:
            self.events.append("died")


def on_events(world):
    """Do what each event says."""
    while world.events:
        world.events.pop()
        world.start()


def reconcile(world, desired):
    """Look at what there is, and close the gap."""
    world.events.clear()    # a hint that something changed, nothing more
    while len(world.running) < desired:
        world.start()
    while len(world.running) > desired:
        world.stop()
