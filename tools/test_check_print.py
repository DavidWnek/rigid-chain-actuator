#!/usr/bin/env python3
"""Checks that check_print.py tells a printable shape from one that is not.

    python3 tools/test_check_print.py

Every shape here is built from boxes, so the right answer is known.
"""
import math
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_print as cp


def box(x0, y0, z0, x1, y1, z1, lean=0.0):
    """Triangles of a box.  lean shifts it along x by that much per unit of height."""
    c = np.array([[x, y, z] for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)], float)
    c[:, 0] += lean * (c[:, 2] - z0)
    quads = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return np.array([c[[q[i] for i in t]] for q in quads for t in ((0, 1, 2), (0, 2, 3))])


def check(*boxes, **kw):
    kw.setdefault("px", 0.1)
    return cp.check_mesh(np.concatenate(boxes), **kw)


class CheckPrint(unittest.TestCase):
    def test_block_needs_nothing(self):
        r = check(box(0, 0, 0, 10, 10, 10))
        self.assertEqual(r["support"], 0)
        self.assertEqual(r["bridged"], 0)

    def test_mushroom_needs_support(self):
        # a 20 x 20 cap on a 4 x 4 stalk: nearly all of the cap hangs in the air
        r = check(box(8, 8, 0, 12, 12, 10), box(0, 0, 10, 20, 20, 12))
        self.assertGreater(r["support"], 300)
        self.assertLess(r["support"], 400)
        self.assertAlmostEqual(r["spots"][0][1], 10.0, places=6)      # and it says where

    def test_short_bridge_is_a_bridge(self):
        # a deck across a 10 mm gap between two walls
        r = check(box(0, 0, 0, 4, 10, 10), box(14, 0, 0, 18, 10, 10), box(0, 0, 10, 18, 10, 12))
        self.assertEqual(r["support"], 0)
        self.assertGreater(r["bridged"], 80)
        self.assertAlmostEqual(r["longest"], 10, delta=0.8)

    def test_long_bridge_is_not(self):
        r = check(box(0, 0, 0, 4, 10, 10), box(34, 0, 0, 38, 10, 10), box(0, 0, 10, 38, 10, 12))
        self.assertGreater(r["support"], 250)
        # ... unless it is allowed to be that long
        r = check(box(0, 0, 0, 4, 10, 10), box(34, 0, 0, 38, 10, 10), box(0, 0, 10, 38, 10, 12), bridge_max=40)
        self.assertEqual(r["support"], 0)

    def test_shelf_held_at_one_end_is_not_a_bridge(self):
        r = check(box(0, 0, 0, 4, 10, 10), box(0, 0, 10, 14, 10, 12))
        self.assertGreater(r["support"], 80)

    def test_overhang_angle(self):
        gentle = check(box(0, 0, 0, 10, 10, 10, lean=math.tan(math.radians(40))))
        steep = check(box(0, 0, 0, 10, 10, 10, lean=math.tan(math.radians(60))))
        self.assertEqual(gentle["support"], 0)
        self.assertGreater(steep["support"], 5)
        # the limit can be moved
        self.assertEqual(check(box(0, 0, 0, 10, 10, 10, lean=math.tan(math.radians(60))), angle=65)["support"], 0)

    def test_bed_height_does_not_matter(self):
        r = check(box(0, 0, 5, 10, 10, 15))
        self.assertEqual(r["support"], 0)

    def test_bad_file(self):
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "test_check_print.py")
        with self.assertRaises(ValueError):
            cp.load_stl(path)


if __name__ == "__main__":
    unittest.main()
