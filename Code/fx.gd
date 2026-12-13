extends RefCounted

const RUNNER_DEBUFF = 0.4
const TAGGER_DEBUFF = 0.99

# the FUNKY shi

const EFFECTS = {
	"gotta go fast": {"text": "gotta go fast", "bad": 0, "time": 12.0, "mods": {"speed": 1.35}},
	"moon_boots": {"text": "moon boots", "bad": 0, "time": 12.0, "mods": {"jump": 1.6, "grav": 0.5}},
	"smooth like butta": {"text": "butta", "bad": 0, "time": 15.0, "mods": {"slick": 0.25}},
	"rocket": {"text": "got dem hops", "bad": 0, "time": 8.0, "mods": {"jump": 2.0}},
	"molasses": {"text": "mo lass es", "bad": 1, "time": 10.0, "mods": {"speed": 0.6}},
	"lead": {"text": "toes of tungsten", "bad": 1, "time": 12.0, "mods": {"jump": 0.55, "grav": 1.6}},
	"fisheye": {"text": "eye?", "bad": 1, "time": 12.0, "mods": {"fov": 45.0}},
	"max sens": {"text": "MAXIMUM!", "bad": 2, "time": 12.0, "mods": {"turn": 3.0, "curve": 1.7}},
	"SWITCH!": {"text": "SWITCH!", "bad": 2, "time": 10.0, "mods": {"turn": -1.0}},
	"anchor": {"text": "ANCHOR", "bad": 3, "time": 8.0, "mods": {"speed": 0.35, "jump": 0.4}},
	"ultra sens": {"text": "PLUS ULTRA!!!", "bad": 3, "time": 10.0, "mods": {"turn": 6.0, "curve": 2.0}},
	"when you got that nausea": {"text": "nausea", "bad": 3, "time": 10.0, "mods": {"turn": -4.0, "curve": 1.8}},
}

const TWISTS = {
	"apollo #idk": {"text": "on da moon", "time": 12.0, "mods": {"grav": 0.3}},
	"FAT": {"text": "eat less", "time": 12.0, "mods": {"grav": 2.0}},
	"case of the speeds": {"text": "zoom", "time": 10.0, "mods": {"speed": 1.5}},
	"WIDE": {"text": "yeah uh", "time": 12.0, "mods": {"fov": 50.0}},
	"SWITCH! but everyone": {"text": "have fun with inverted 'controls'", "time": 10.0, "mods": {"turn": -1.0}},
	"hyperbody": {"text": "try max sens once", "time": 10.0, "mods": {"turn": 3.0, "curve": 1.7}},
	"sneeze": {"text": "achoo!", "instant": "sneeze"},
	"LETS GO GAMBLING!!": {"text": "thanks raxd", "instant": "swap"},
	"rain": {"text": "it's raining pillars!", "instant": "rain"},
}

static func ids(low: int, high: int) -> Array:
	var out = []
	for id in EFFECTS:
		var b = EFFECTS[id].bad
		if b >= low and b <= high:
			out.append(id)
	return out

static func roll(tagger: bool, extra_bad: bool) -> String:
	if extra_bad:
		return ids(3, 3).pick_random()
	var chance = TAGGER_DEBUFF if tagger else RUNNER_DEBUFF
	if randf() < chance:
		return ids(1, 2).pick_random()
	return ids(0, 0).pick_random()
