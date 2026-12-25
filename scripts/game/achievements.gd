extends RefCounted
class_name Achievements
## Achievement list and unlock checks. Rewards coins; some unlock items.

const LIST := [
	{"id": "first_finish", "name": "First Ride", "desc": "Finish any level", "reward": 50},
	{"id": "flip1", "name": "Flipper", "desc": "Do your first flip", "reward": 50},
	{"id": "flip50", "name": "Spin Doctor", "desc": "Do 50 flips", "reward": 300},
	{"id": "flip250", "name": "Gravity Who?", "desc": "Do 250 flips", "reward": 1000},
	{"id": "crash25", "name": "Bouncy Rider", "desc": "Crash 25 times", "reward": 100},
	{"id": "stars10", "name": "Rising Star", "desc": "Collect 10 stars", "reward": 150},
	{"id": "stars50", "name": "Star Hunter", "desc": "Collect 50 stars", "reward": 600},
	{"id": "stars144", "name": "Legend", "desc": "Collect every star", "reward": 3000},
	{"id": "world1", "name": "Canyon Champ", "desc": "Finish Sunrise Canyon", "reward": 200},
	{"id": "world6", "name": "Moonwalker", "desc": "Finish Moon Base", "reward": 1000},
	{"id": "coins1000", "name": "Coin Collector", "desc": "Earn 1,000 coins", "reward": 200},
	{"id": "bikes4", "name": "Garage Owner", "desc": "Own 4 bikes", "reward": 400},
	{"id": "air60", "name": "Frequent Flyer", "desc": "Spend 60 s in the air", "reward": 250},
]

static func max_stars() -> int:
	var t := 0
	for w in Db.worlds.size():
		t += Db.level_count(w) * 3
	return t

static func check() -> Array:
	var s: Dictionary = Save.data.stats
	var got := []
	var conds := {
		"first_finish": s.get("finishes", 0) >= 1,
		"flip1": s.get("flips", 0) >= 1,
		"flip50": s.get("flips", 0) >= 50,
		"flip250": s.get("flips", 0) >= 250,
		"crash25": s.get("crashes", 0) >= 25,
		"stars10": Save.total_stars() >= 10,
		"stars50": Save.total_stars() >= 50,
		"stars144": Save.total_stars() >= Achievements.max_stars(),
		"world1": Save.level_done(0, Db.level_count(0) - 1),
		"world6": Save.level_done(5, Db.level_count(5) - 1),
		"coins1000": s.get("coins_total", 0) >= 1000,
		"bikes4": Save.data.owned_bikes.size() >= 4,
		"air60": s.get("air_time", 0.0) >= 60.0,
	}
	for a in LIST:
		if conds.get(a.id, false) and not Save.has_ach(a.id):
			Save.data.ach.append(a.id)
			Save.add_coins(a.reward)
			got.append(a)
	if got.size() > 0:
		Save.data["ach_new"] = Save.data.get("ach_new", []) + got.map(func(a): return a.id)
	return got
