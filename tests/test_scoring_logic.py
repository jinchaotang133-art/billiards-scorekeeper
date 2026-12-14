#!/usr/bin/env python3
"""镜像 ScoreStore.swift 的追分计分逻辑，验证 14710 口径。
Swift 无法在当前 Linux 机器编译时，用此脚本验证算法本身。
"""
import unittest

VALUES = dict(normal=4, small=7, big=10, golden=4, foul=1)

def upstream(order, index):
    pos = order.index(index)
    return order[(pos - 1) % len(order)]

def chase3(scores, order, actor, event, v=VALUES):
    scores = list(scores)
    up = upstream(order, actor)
    others = [i for i in range(3) if i != actor]
    if event == "normal":
        scores[actor] += v["normal"]; scores[up] -= v["normal"]
    elif event == "small":
        scores[actor] += v["small"]; scores[up] -= v["small"]
    elif event == "big":
        scores[actor] += v["big"] * 2
        for i in others: scores[i] -= v["big"]
    elif event == "golden":
        scores[actor] += v["golden"] * 2
        for i in others: scores[i] -= v["golden"]
    elif event == "foul":
        scores[actor] -= v["foul"]; scores[up] += v["foul"]
    return scores

def chase2(scores, actor, event, v=VALUES):
    scores = list(scores)
    other = 1 - actor
    delta = {"normal": v["normal"], "small": v["small"], "big": v["big"], "golden": v["golden"]}[event] \
        if event != "foul" else None
    if event == "foul":
        scores[actor] -= v["foul"]; scores[other] += v["foul"]
    else:
        scores[actor] += delta; scores[other] -= delta
    return scores

class TestChase3(unittest.TestCase):
    order = [0, 1, 2]  # 0开球, 1下家, 2末家；1的上家是0，0的上家是2
    def test_upstream(self):
        self.assertEqual(upstream(self.order, 0), 2)
        self.assertEqual(upstream(self.order, 1), 0)
        self.assertEqual(upstream(self.order, 2), 1)
    def test_normal_only_upstream_pays(self):
        self.assertEqual(chase3([0,0,0], self.order, 1, "normal"), [-4, 4, 0])
    def test_small_gold_only_upstream_pays(self):
        self.assertEqual(chase3([0,0,0], self.order, 2, "small"), [0, -7, 7])
    def test_big_gold_both_pay(self):
        self.assertEqual(chase3([0,0,0], self.order, 0, "big"), [20, -10, -10])
    def test_golden_nine_both_pay(self):
        self.assertEqual(chase3([0,0,0], self.order, 0, "golden"), [8, -4, -4])
    def test_foul_to_upstream(self):
        self.assertEqual(chase3([0,0,0], self.order, 0, "foul"), [-1, 0, 1])
    def test_zero_sum_all_events(self):
        for actor in range(3):
            for event in ["normal", "small", "big", "golden", "foul"]:
                self.assertEqual(sum(chase3([5,-2,3], self.order, actor, event)), 6)
    def test_custom_values(self):
        v = dict(normal=3, small=5, big=8, golden=3, foul=2)
        self.assertEqual(chase3([0,0,0], self.order, 1, "big", v), [-8, 16, -8])

class TestChase2(unittest.TestCase):
    def test_defaults(self):
        self.assertEqual(chase2([0,0], 0, "normal"), [4, -4])
        self.assertEqual(chase2([0,0], 1, "small"), [-7, 7])
        self.assertEqual(chase2([0,0], 0, "big"), [10, -10])
        self.assertEqual(chase2([0,0], 0, "golden"), [4, -4])
        self.assertEqual(chase2([0,0], 1, "foul"), [1, -1])

if __name__ == "__main__":
    unittest.main(verbosity=2)
