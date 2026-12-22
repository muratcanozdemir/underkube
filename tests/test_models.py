import http.client
import socket
import sys
import tempfile
import threading
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "src"))

import autoscale
import cgroup
import dns_search
import eviction
import gateway
import lease
import reconcile
import restart
import retries
import scheduler
import throttle
import watch


class ModelTest(unittest.TestCase):
    def test_cgroup_findings(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(cgroup.findings(d), [])
            Path(d, "memory.events").write_text("max 39\noom_kill 1\n")
            Path(d, "cpu.stat").write_text("nr_periods 30\nnr_throttled 15\nthrottled_usec 2000000\n")
            self.assertEqual(cgroup.findings(d), ["1 process(es) OOM-killed",
                                                  "throttled in 50% of periods, 2.0 s in all"])

    def test_throttle(self):
        self.assertEqual(throttle.latency(50, quota_ms=100), 50)
        self.assertEqual(throttle.latency(50, quota_ms=20), 210)
        self.assertEqual(throttle.latency(50, quota_ms=20, threads=8), 201.25)

    def test_dns_matches_the_lab(self):
        search = ["default.svc.cluster.local", "svc.cluster.local", "cluster.local"]
        out = (Path(__file__).parent.parent / "lab/out/dns.txt").read_text()
        for ndots, block in ((5, 1), (2, 3)):
            seen = [tuple(l.split()[1:]) for l in out.split("== ")[block].splitlines() if "asked" in l]
            self.assertEqual(seen, dns_search.queries("api.example.com", search, ndots, {"api.example.com"}))

    def test_scheduler(self):
        node = scheduler.Node("n1", cpu=7000, memory=8000)
        for name, cpu in (("a", 4000), ("b", 3000)):
            self.assertEqual(scheduler.schedule(scheduler.Pod(name, cpu=cpu), [node])[0], "n1")
        self.assertEqual(scheduler.schedule(scheduler.Pod("c", cpu=1), [node]),
                         (None, {"n1": ["Insufficient cpu"]}))
        where, victims = scheduler.schedule(scheduler.Pod("d", cpu=2000, priority=1), [node])
        self.assertEqual((where, [v.name for v in victims]), ("n1", ["a"]))

    def test_eviction(self):
        pods = [eviction.Running("within", 900, request=1000),
                eviction.Running("important", 500, request=100, priority=10),
                eviction.Running("greedy", 300, request=100),
                eviction.Running("greediest", 600, request=100)]
        self.assertEqual([p.name for p in eviction.ranking(pods)],
                         ["greediest", "greedy", "important", "within"])

    def test_lost_event(self):
        for control, expected in ((reconcile.on_events, 2), (lambda w: reconcile.reconcile(w, 3), 3)):
            world = reconcile.World()
            reconcile.reconcile(world, 3)
            world.crash(delivered=False)
            control(world)
            self.assertEqual(len(world.running), expected)

    def test_watch(self):
        store = watch.Store()
        first = store.put("a", 1)
        informer = watch.Informer(store)
        store.put("a", 2, expect=first)
        with self.assertRaises(watch.Conflict):
            store.put("a", 3, expect=first)
        self.assertEqual(informer.cache["a"][1], 1)      # stale until it syncs
        self.assertEqual(informer.sync(), {"a"})
        store.put("a", None)
        store.put("b", 1)
        store.compact()
        self.assertEqual(informer.sync(), {"a", "b"})
        self.assertEqual((sorted(informer.cache), informer.lists), (["b"], 2))

    def test_lease(self):
        store, resource = watch.Store(), lease.Resource()
        a, b = lease.Candidate("a", store), lease.Candidate("b", store)
        self.assertTrue(a.tick(0))
        self.assertFalse(b.tick(1))
        self.assertTrue(b.tick(16))                      # a has paused and not renewed
        resource.write(b.token, "from b")
        with self.assertRaises(watch.Conflict):
            resource.write(a.token, "from a, late")
        # b's clock running fast breaks "one believer at a time":
        store = watch.Store()
        a, b = lease.Candidate("a", store), lease.Candidate("b", store)
        a.tick(0), b.tick(0)
        self.assertTrue(b.tick(20))                      # 20 s by b, only 10 really
        self.assertTrue(a.believes_leader(10) and b.believes_leader(20))

    def test_restart(self):
        self.assertEqual(restart.start_times(0, 8), [0, 0, 10, 30, 70, 150, 310, 610])
        self.assertEqual(restart.start_times(600, 3), [0, 600, 1200])

    def test_autoscale(self):
        self.assertEqual(autoscale.desired_replicas(4, 90, 50), 8)
        self.assertEqual(autoscale.desired_replicas(4, 52, 50), 4)
        self.assertEqual(autoscale.rollout_bounds(10), (13, 8))
        self.assertEqual(autoscale.rollout(4)[-1], (0, 4, 4))
        stuck = autoscale.rollout(4, healthy=False)[-1]
        self.assertEqual(stuck, (3, 2, 0))

    def test_retries(self):
        self.assertEqual(retries.attempts_at_bottom(3, 3), 27)
        calm = retries.queue(8, 10, timeout=3, retries=2, seconds=60)
        self.assertEqual(calm[-1], 8)
        storm = retries.queue(8, 10, timeout=3, retries=2, seconds=200, outage=range(10, 20))
        self.assertEqual(sum(storm[-50:]), 0)            # the cause is long gone
        patient = retries.queue(8, 10, timeout=3, retries=0, seconds=200, outage=range(10, 20))
        self.assertEqual(sum(patient[-50:]), 50 * 8)     # without retries it drains, and recovers
        light = retries.queue(3, 10, timeout=3, retries=2, seconds=200, outage=range(10, 20))
        self.assertEqual(light[-1], 3)

    def test_gateway(self):
        backends = []
        server = gateway.proxy(backends, timeout=0.3)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)

        def status():
            connection = http.client.HTTPConnection(*server.server_address, timeout=5)
            connection.request("GET", "/")
            code = connection.getresponse().status
            connection.close()
            return code

        self.assertEqual(status(), 503)                  # no endpoints
        with socket.create_server(("127.0.0.1", 0)) as silent:
            backends[:] = [silent.getsockname()[1]]
            self.assertEqual(status(), 504)              # connected, never answered
        self.assertEqual(status(), 502)                  # the same port, now closed


if __name__ == "__main__":
    unittest.main()
