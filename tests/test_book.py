"""The book's examples run, and its includes and links resolve."""

import contextlib
import io
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "doc"
sys.path.insert(0, str(ROOT / "src"))


def pages():
    return {p.name: p.read_text() for p in sorted(DOCS.glob("*.md"))}


def prose(text):
    return re.sub(r"`[^`\n]*`", "", re.sub(r"^```.*?^```", "", text, flags=re.M | re.S))


def anchors(text):
    """The ids mdBook gives headings."""
    headings = re.findall(r"^#{1,6}\s+(.*?)\s*$", re.sub(r"^```.*?^```", "", text, flags=re.M | re.S), re.M)
    return {re.sub(r"[^\w\- ]", "", re.sub(r"[`*]", "", h).lower()).replace(" ", "-") for h in headings}


class BookTest(unittest.TestCase):
    def test_python_examples_run(self):
        for name, text in pages().items():
            for block in re.findall(r"^```python(?:,demo)?\n(.*?)^```", text, re.M | re.S):
                if "{{#include" not in block:
                    with self.subTest(page=name):
                        with contextlib.redirect_stdout(io.StringIO()):
                            exec(compile(block, name, "exec"), {})

    def test_includes_exist_and_are_not_empty(self):
        for name, text in pages().items():
            for target in re.findall(r"\{\{#include (.+?)\}\}", text):
                path, _, anchor = target.partition(":")
                with self.subTest(page=name, include=target):
                    self.assertTrue((DOCS / path).is_file())
                    self.assertTrue((DOCS / path).read_text().strip(), "empty")
                    if anchor:
                        self.assertIn(f"ANCHOR: {anchor}\n", (DOCS / path).read_text())

    def test_every_experiment_is_in_the_book_with_its_output(self):
        book = "".join(pages().values())
        for kind in ("lab", "k8s"):
            for out in (ROOT / kind / "out").glob("*.txt"):
                with self.subTest(output=f"{kind}/{out.name}"):
                    self.assertIn(f"{{{{#include ../{kind}/out/{out.name}}}}}", book)

    def test_links_resolve(self):
        all_pages = pages()
        for name, text in all_pages.items():
            for target in re.findall(r"\]\(([^)\s]+)\)", prose(text)):
                if re.match(r"[a-z]+:|demo/", target):   # external, or a file that the build fetches
                    continue
                page, _, fragment = target.partition("#")
                with self.subTest(page=name, link=target):
                    self.assertIn(page or name, all_pages)
                    if fragment:
                        self.assertIn(fragment, anchors(all_pages[page or name]))

    def test_every_chapter_says_how_to_diagnose_and_ends_on_a_change(self):
        front = {"SUMMARY.md", "introduction.md", "method.md", "running.md", "symptoms.md",
                 "principles.md", "licenses.md", "drills.md"}
        for name, text in pages().items():
            if name not in front:
                with self.subTest(page=name):
                    self.assertIn("\n## Change one thing\n", text)
                    if name != "runbook.md":    # all of it is diagnosis
                        self.assertIn("\n## Diagnosing\n", text)

    def test_every_chapter_is_in_the_symptom_index(self):
        indexed = set(re.findall(r"\]\(([a-z_]+\.md)", pages()["symptoms.md"]))
        for name, text in pages().items():
            if "\n## Diagnosing\n" in text:
                with self.subTest(page=name):
                    self.assertIn(name, indexed)

    def test_every_linux_demo_has_its_script(self):
        for name, text in pages().items():
            for lab in re.findall(r'data-lab="([^"]+)"', text):
                with self.subTest(page=name, lab=lab):
                    self.assertTrue((ROOT / "lab" / f"{lab}.sh").is_file())

    def test_every_linux_demo_styles_its_terminal(self):
        for name, text in pages().items():
            if 'class="vm-lab"' in text:
                with self.subTest(page=name):
                    self.assertIn('href="demo/vendor/@xterm/xterm/xterm.css"', text)

    def test_summary_lists_every_page(self):
        listed = set(re.findall(r"\]\(([^)]+\.md)\)", (DOCS / "SUMMARY.md").read_text()))
        self.assertEqual(listed, set(pages()) - {"SUMMARY.md"})


if __name__ == "__main__":
    unittest.main()
