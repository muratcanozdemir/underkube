import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "src"))

from cascade import ALSO_ROOT, CAUSED_BY, GRAPH, NODES, SIGNS, TAGS, fewest_cuts, loops, page
from evidence import CAUSE, COMMANDS, LINK, OWN, SIGNATURES, WITHOUT, evidence


class CascadeTest(unittest.TestCase):
    def test_every_link_leads_to_a_node(self):
        for node, effects in GRAPH.items():
            risk = NODES[node][3]
            for target in effects + ([risk] if risk else []):
                self.assertIn(target, NODES, node)

    def test_every_node_leads_back_to_a_root_cause(self):
        reached = {node for node in GRAPH if not CAUSED_BY[node]}
        while more := {b for a in reached for b in GRAPH[a]} - reached:
            reached |= more
        self.assertEqual(reached, set(GRAPH))

    def test_the_cuts_break_every_loop(self):
        cut = set(fewest_cuts())
        for cycle in loops():
            self.assertTrue(cut & set(cycle), cycle)

    def test_tags_can_tell_every_room_apart(self):
        known = {tag for group in TAGS.values() for tag in group}
        self.assertEqual(set(SIGNS), set(NODES))
        self.assertEqual({tag for signs in SIGNS.values() for tag in signs}, known)
        self.assertEqual(len({frozenset(signs) for signs in SIGNS.values()}), len(NODES))

    def test_every_link_says_what_to_run(self):
        links = {(a, b) for a in GRAPH for b in GRAPH[a]}
        self.assertLessEqual(set(LINK), links)
        self.assertEqual({a for a, _ in links} - set(CAUSE), set())
        for key, _ in list(CAUSE.values()) + list(LINK.values()):
            self.assertIn(key, COMMANDS.keys() | OWN.keys())

    def test_every_room_has_something_to_run(self):
        rooms = page().split("\n## ")
        for node in GRAPH:
            title = NODES[node][0]
            room = next(r for r in rooms if r.startswith(title + "\n"))
            self.assertTrue("```sh" in room or "your own metrics" in room, title)

    def test_no_verdict_before_its_check(self):
        for room in page().split("\n## ")[1:]:
            title, _, body = room.partition("\n")
            if "root cause.**" in body:
                before = body[:body.index("root cause.**")]
                self.assertTrue("```sh" in before or "your own metrics" in before, title)

    def test_every_cause_can_be_the_root(self):
        rooms = page().split("\n## ")
        causes = list(NODES)[:list(NODES).index("etcd_unhealthy")]   # listed first
        for node in causes:
            title = NODES[node][0]
            room = next(r for r in rooms if r.startswith(title + "\n"))
            self.assertIn("root cause.**", room, title)

    def test_rooms_that_are_also_roots_have_causes(self):
        for node in ALSO_ROOT:
            self.assertTrue(CAUSED_BY[node], node)

    def test_signatures_name_commands_and_rooms(self):
        for key, _, node in SIGNATURES:
            self.assertIn(key, COMMANDS)
            self.assertIn(node, NODES)
        self.assertLessEqual(set(WITHOUT), set(NODES))

    def test_one_room_never_gives_two_causes_the_same_answer(self):
        for node in GRAPH:
            answers = [evidence(cause, node) for cause in CAUSED_BY[node]]
            self.assertEqual(len(answers), len(set(answers)), node)

    def test_the_page_is_up_to_date(self):
        self.assertEqual((ROOT / "doc" / "runbook.md").read_text(), page())


if __name__ == "__main__":
    unittest.main()
