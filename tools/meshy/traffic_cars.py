# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Catalogue of the Meshy community traffic and police cars (CC0), built by traffic_build.py.

Every name is fictional (source titles that name real cars are not used anywhere in the game).
Row keys (DEFAULTS fill the rest):
  src      Meshy community post id + task id (CREDITS.md has the author and post URL)
  length   real length in metres (uniform scale; the Meshy buses are stubby, so their length is
           set from a real roof height of ~3.1-3.6 m: they read as midi buses)
  yaw      degrees about Blender Z that put the car's front on -Y (Meshy fronts: -X -> 90, +X -> -90)
  tris     triangle budget (cars 15-25k, buses/trucks up to 35k)
  blank    boxes painted out (real badges, plates, lettering): (x0, x1, y0, y1, z0, z1) car space,
           metres, front -Y, z up from the tyres; optional 7th item = RGB fill
  lamps    overrides for the lamp finder ({"off": True} = let CarModel add its lamp strips)
  glass    (z share of height, |x| share of half width) for dark glass faces, or None
  drop     reason the model is not shipped (kept here so nobody re-adds it blind)
Raw downloads live in ~/Projects/sendit-asset-inbox/raw/<slot>/ (never in the repo).
"""

def F(x0, x1, z0, z1, *fill):
    """Front-face box (badge/plate on the nose): any y in the front 0.8 m."""
    return ("front", x0, x1, z0, z1) + fill


def R(x0, x1, z0, z1, *fill):
    """Rear-face box: any y in the rear 0.8 m."""
    return ("rear", x0, x1, z0, z1) + fill


def S(y0, y1, z0, z1, *fill):
    """Both flanks (mirrored badge on each side): y range, any |x| beyond 0.5 m."""
    return ("sides", y0, y1, z0, z1) + fill


DEFAULTS = {"yaw": 90.0, "tris": 20000, "tex": 1024, "jpeg": 84, "metal": 0.25, "rough": 0.45,
            "blank": [], "lamps": {}, "glass": None, "police": False}

CARS = {
    "sedan_ardent": {"slot": "traffic_28", "desc": "White sport sedan", "length": 4.85, "tris": 20000, "blank": [F(-0.1, 0.1, 0.45, 0.64), F(0.38, 0.85, 0.2, 0.42), R(-0.16, 0.16, 0.8, 1.04, (0.88, 0.88, 0.89)), R(-0.38, 0.38, 0.58, 0.84, (0.88, 0.88, 0.89))], "drop": "pulled after the lamp/glass fix: the decimated nose is a crumple of flat facets with dark jagged grille shards at close range"},
    "sedan_bastion": {"slot": "traffic_269", "desc": "Dark blue saloon", "length": 4.6, "tris": 20000, "blank": [F(-0.12, 0.12, 0.6, 0.8), F(-0.24, 0.24, 0.4, 0.6), R(-0.27, 0.27, 0.74, 1.14)]},
    "sedan_corvan": {"slot": "traffic_280", "desc": "Silver modern sedan", "length": 4.8, "tris": 20000},
    "sedan_dresk": {"slot": "traffic_285", "desc": "Blue muscle sedan", "length": 4.95, "tris": 20000, "blank": [F(0.2, 0.48, 0.62, 0.8), R(-0.3, 0.3, 0.52, 0.67)], "lamps": {"tail": [R(-0.75, -0.42, 0.8, 1.0), R(0.42, 0.75, 0.8, 1.0)]}},
    "sedan_elmira": {"slot": "traffic_290", "desc": "Compact white sedan", "length": 4.5, "tris": 20000, "blank": [F(-0.08, 0.08, 0.61, 0.74), R(-0.33, 0.33, 0.71, 0.87), R(-0.08, 0.08, 0.93, 1.05)]},
    "sedan_fenra": {"slot": "traffic_291", "desc": "Gold sedan", "length": 4.75, "tris": 20000, "blank": [F(-0.11, 0.11, 0.6, 0.8, (0.5, 0.5, 0.52)), R(-0.32, 0.32, 0.74, 1.1, (0.82, 0.62, 0.3))]},
    "liftback_glyde": {"slot": "traffic_293", "desc": "Purple electric liftback", "length": 5.0, "tris": 20000, "blank": [F(-0.32, 0.32, 0.46, 0.84), R(-0.32, 0.32, 0.6, 0.85), R(-0.08, 0.08, 0.92, 1.1)]},
    "suv_harrow": {"slot": "traffic_319", "desc": "Black SUV", "length": 4.9, "tris": 22000, "blank": [F(-0.2, 0.2, 0.8, 0.96), R(-0.05, 0.42, 1.15, 1.32), R(-0.1, 0.1, 0.62, 0.78)]},
    "suv_istra": {"slot": "traffic_363", "desc": "White SUV", "length": 4.7, "tris": 22000, "blank": [F(-0.22, 0.22, 0.45, 0.66)]},
    "suv_juniper": {"slot": "traffic_378", "desc": "White crossover", "length": 4.8, "tris": 22000, "blank": [F(-0.12, 0.12, 0.7, 0.88), F(-0.2, 0.2, 0.43, 0.6), R(-0.22, 0.22, 0.45, 0.63)]},
    "suv_karst": {"slot": "traffic_393", "desc": "Sky blue boxy off-roader", "length": 4.9, "tris": 22000, "blank": [F(-0.32, 0.32, 1.03, 1.17), F(-0.22, 0.22, 0.6, 0.75), R(-0.6, 0.6, 0.44, 0.58)]},
    "suv_lumen": {"slot": "traffic_397", "desc": "Blue crossover", "length": 4.6, "tris": 22000, "blank": [F(-0.3, 0.3, 0.47, 0.63), F(-0.1, 0.1, 0.8, 0.93), R(-0.32, 0.32, 0.9, 1.06), R(-0.08, 0.08, 1.11, 1.23)]},
    "pickup_marlo": {"slot": "traffic_512", "desc": "White crew-cab pickup", "length": 5.4, "tris": 22000, "blank": [F(-0.12, 0.12, 0.79, 0.93), R(-0.08, 0.08, 1.06, 1.18)]},
    "pickup_norrel": {"slot": "traffic_576", "desc": "White pickup", "length": 5.3, "tris": 22000, "blank": [F(-0.1, 0.1, 0.84, 0.98), R(-0.08, 0.08, 1.13, 1.27), R(-0.22, 0.22, 0.6, 0.76)]},
    "pickup_oaken": {"slot": "traffic_566", "desc": "Black classic pickup", "length": 5.4, "tris": 22000, "blank": [F(-0.12, 0.12, 0.75, 0.9), F(-0.18, 0.18, 0.4, 0.55), R(-0.1, 0.1, 1.04, 1.2), R(-0.2, 0.2, 0.42, 0.58)]},
    "van_pell": {"slot": "traffic_674", "desc": "Black people carrier", "length": 5.1, "tris": 22000, "blank": [F(-0.17, 0.17, 0.62, 0.94), F(-0.2, 0.2, 0.48, 0.63), R(-0.3, -0.12, 0.56, 0.68)], "drop": "pulled after the lamp/glass fix: at garage-close range its decimated body and windows read as shattered flat facets (black van, every facet mirrors the light)"},
    "van_quell": {"slot": "traffic_687", "desc": "White high-roof minibus", "length": 5.4, "tris": 22000, "blank": [F(-0.34, 0.22, 0.95, 1.25, (0.86, 0.87, 0.88)), F(-0.2, 0.2, 0.4, 0.54), R(0.08, 0.75, 0.63, 1.07)]},
    "ambulance_rescue": {"slot": "traffic_689", "desc": "Ambulance van", "length": 5.6, "tris": 24000, "drop": "livery texture is smeared and melted on every side; reads as a broken model"},
    "bus_school": {"slot": "traffic_697", "desc": "Yellow school bus", "length": 8.7, "tris": 32000, "blank": [F(-0.13, 0.13, 1.33, 1.58)]},
    "bus_city_blue": {"slot": "traffic_711", "desc": "Blue city bus", "length": 8.6, "tris": 34000, "blank": [F(-0.6, 1.0, 0.9, 1.17), S(-1.7, 0.5, 1.1, 1.6, (0.75, 0.08, 0.05)), S(2.85, 3.4, 0.4, 0.68)]},
    "coach_blue": {"slot": "traffic_720", "desc": "Blue coach", "length": 10.3, "tris": 34000},
    "bus_city_retro": {"slot": "traffic_730", "desc": "Cream and red retro city bus", "length": 8.4, "tris": 34000, "blank": [F(0.1, 0.72, 1.27, 1.42)]},
    "semi_tractor": {"slot": "traffic_413", "desc": "White semi tractor (no trailer)", "length": 6.2, "tris": 30000, "wheel_r": 0.5, "blank": [F(-0.8, -0.3, 1.55, 1.7), F(-0.68, 0.68, 1.3, 1.62, (0.07, 0.07, 0.08)), F(0.55, 0.85, 1.55, 1.7), S(-1.55, -1.0, 1.5, 1.7)]},
    "box_truck": {"slot": "traffic_424", "desc": "White box truck", "length": 7.6, "tris": 30000, "blank": [F(-0.2, 0.2, 1.29, 1.42), F(-0.32, 0.32, 0.5, 0.65)], "drop": "pulled after the lamp/glass fix: the cargo box has no back wall (from behind you look into a hollow shell), the first thing a player sees of it"},
    "hatch_sorrel": {"slot": "traffic_987", "desc": "Red hatchback", "length": 4.1, "tris": 20000, "blank": [F(-0.09, 0.09, 0.56, 0.72), F(-0.28, 0.28, 0.4, 0.52), R(-0.14, 0.14, 0.74, 0.98, (0.72, 0.1, 0.04)), R(-0.28, 0.28, 0.42, 0.55, (0.72, 0.1, 0.04))], "lamps": {"tail": [R(-0.78, -0.4, 0.78, 0.95), R(0.4, 0.78, 0.78, 0.95)]}},
    "hatch_tamsin": {"slot": "traffic_996", "desc": "White hatchback", "length": 4.2, "tris": 20000, "blank": [F(-0.09, 0.09, 0.66, 0.82), F(-0.25, 0.25, 0.5, 0.63), R(-0.3, 0.3, 0.88, 1.02)]},
    "micro_umbra": {"slot": "traffic_1006", "desc": "White city microcar", "length": 3.5, "tris": 20000, "wheel_r": 0.31, "blank": [F(-0.25, 0.25, 0.79, 0.95, (0.9, 0.9, 0.9)), R(-0.2, 0.2, 0.95, 1.07, (0.9, 0.9, 0.9)), R(-0.28, 0.28, 0.8, 0.94, (0.9, 0.9, 0.9))], "lamps": {"tail": [R(-0.75, -0.45, 0.86, 1.03), R(0.45, 0.75, 0.86, 1.03)]}},
    "hatch_vigo": {"slot": "traffic_1047", "desc": "Blue tuned hatchback", "length": 3.9, "tris": 20000, "blank": [F(-0.08, 0.08, 0.47, 0.61), R(-0.07, 0.07, 0.74, 0.86), R(-0.25, 0.25, 0.56, 0.7)]},
    "hatch_wren": {"slot": "traffic_1053", "desc": "Yellow city hatchback", "length": 3.8, "tris": 20000, "blank": [F(-0.35, 0.35, 0.24, 0.38), R(-0.4, 0.4, 0.72, 0.9)]},
    "hatch_xeno": {"slot": "traffic_1057", "desc": "Silver rally hatchback", "length": 4.1, "tris": 20000},
    "taxi_amber": {"slot": "traffic_1067", "desc": "Yellow taxi", "length": 4.7, "tris": 20000, "blank": [F(-0.09, 0.09, 0.6, 0.74), F(-0.2, 0.2, 0.32, 0.48), R(-0.08, 0.08, 0.91, 1.03), R(-0.22, 0.22, 0.7, 0.86)]},
    "police_suv_night": {"slot": "police_383", "desc": "Black police SUV", "length": 5.0, "tris": 24000, "police": True, "heat": 4, "blank": [F(-0.12, 0.12, 0.86, 1.0), R(-0.32, 0.32, 0.95, 1.1), S(-0.75, 0.35, 0.62, 0.78, (0.02, 0.02, 0.025))], "lamps": {"head": [F(-0.9, -0.55, 0.92, 1.1), F(0.55, 0.9, 0.92, 1.1)], "tail": [R(-0.95, -0.7, 0.94, 1.24), R(0.7, 0.95, 0.94, 1.24)]}},
    "police_suv_white": {"slot": "police_815", "desc": "White police SUV", "length": 4.9, "tris": 24000, "police": True, "blank": [F(-0.12, 0.12, 0.93, 1.08), F(-0.32, 0.32, 0.53, 0.7), F(-0.5, 0.5, 1.14, 1.4, (0.86, 0.87, 0.89)), R(-0.4, 0.4, 1.0, 1.17), S(-2.6, 2.6, 0.5, 1.13, (0.86, 0.87, 0.89)), S(1.5, 2.05, 1.0, 1.35)], "lamps": {"head": [F(-0.95, -0.5, 0.98, 1.13), F(0.5, 0.95, 0.98, 1.13)], "tail": [R(-0.95, -0.65, 0.95, 1.27), R(0.65, 0.95, 0.95, 1.27)]}},
    "police_suv_slick": {"slot": "police_832", "desc": "Black and white police SUV", "length": 5.0, "tris": 24000, "police": True, "heat": 5, "drop": "the 5.4M-face scan comes out as a smeared black blob after decimation (texture and body melt together)"},
    "police_coupe_bw": {"slot": "police_862", "desc": "Black and white police interceptor", "length": 4.8, "tris": 20000, "police": True, "drop": "1.3k-face low-poly model: far cruder than the scanned cars and under the 10k police floor"},
    "police_sedan_blue": {"slot": "police_864", "desc": "White and blue police sedan", "length": 4.6, "tris": 20000, "police": True, "blank": [F(-0.08, 0.08, 0.59, 0.73), F(-0.2, 0.2, 0.8, 0.98), R(-0.08, 0.08, 0.88, 1.02), R(-0.4, 0.4, 1.02, 1.14), S(-0.52, -0.02, 0.55, 0.98, (0.86, 0.87, 0.88)), S(0.25, 0.9, 0.3, 0.47, (0.86, 0.87, 0.88)), S(1.12, 1.7, 0.93, 1.13), (-0.7, 0.7, -0.9, 0.9, 1.3, 2.0)], "lamps": {"tail": [R(-0.85, -0.38, 0.79, 0.96), R(0.38, 0.85, 0.79, 0.96)]}, "drop": "department crest and lettering cover doors, bonnet and roof; painting them out left visible smears over the livery"},
    # --- car pack 2 (CC0 community models, tools/meshy/README.md): coupes, wagons and classics for variety
    "coupe_rivo": {"slot": "g2_16", "desc": "Purple-blue fade 90s sports coupe", "length": 4.55, "blank": [F(-0.21, 0.19, 0.29, 0.51), R(-0.25, 0.26, 0.41, 0.56)], "lamps": {"head": [F(-0.87, -0.31, 0.58, 0.74), F(0.30, 0.86, 0.58, 0.74)], "tail": [R(-0.77, -0.38, 0.78, 0.96), R(0.28, 0.75, 0.78, 0.96)]}},
    "coupe_stellan": {"slot": "g2_7", "desc": "Navy 60s fastback", "length": 4.65, "blank": [F(-0.17, 0.17, 0.63, 0.79), R(-0.12, 0.12, 0.66, 0.86)], "lamps": {"tail": [R(-0.78, -0.35, 0.66, 0.87), R(0.35, 0.78, 0.66, 0.87)]}},
    "coupe_auron": {"slot": "t2_19", "desc": "White rally coupe with side stripes", "length": 4.35, "drop": "real model name printed on both plates, bonnet and boot, plus rally number decals down both flanks"},
    "coupe_brisa": {"slot": "t2_29", "desc": "Blue 80s coupe", "length": 4.6, "blank": [F(-0.10, 0.10, 0.50, 0.72), F(-0.21, 0.21, 0.33, 0.49), R(-0.10, 0.10, 0.75, 0.92), R(-0.31, 0.31, 0.61, 0.80), S(0.5, 1.0, 0.45, 0.64)]},
    "sedan_galen": {"slot": "t2_33", "desc": "Blue 70s sedan with a white roof", "length": 5.4, "blank": [F(-0.09, 0.09, 1.0, 1.17), R(-0.23, 0.25, 0.71, 0.94), S(-1.25, -0.85, 0.55, 0.72)], "lamps": {"head": [F(-0.96, -0.40, 0.63, 0.91), F(0.39, 0.96, 0.63, 0.91)], "tail": [R(-0.96, -0.34, 0.75, 0.94), R(0.34, 0.98, 0.75, 0.94)]}},
    "coupe_caro": {"slot": "t2_37", "desc": "White 80s hatch coupe", "length": 4.3, "blank": [F(-0.09, 0.08, 0.57, 0.71), F(-0.31, 0.28, 0.27, 0.46), R(-0.30, 0.31, 0.54, 0.73), R(-0.07, 0.09, 0.75, 0.89)], "lamps": {"tail": [R(-0.74, -0.38, 0.58, 0.78), R(0.36, 0.72, 0.58, 0.78)]}},
}


def out_path(name):
    return "assets/traffic/meshy_community/%s.glb" % name


# Gameplay defaults by vehicle class (name prefix): collision width m, spawn weight, speed factor,
# lane bias (-1 = slow lanes only), police heat tier. A row may override any of them.
CLASS = {
    "sedan": {"width": 1.85, "weight": 3, "speed": 1.0, "lane": 0},
    "liftback": {"width": 1.9, "weight": 3, "speed": 1.05, "lane": 0},
    "hatch": {"width": 1.8, "weight": 3, "speed": 1.0, "lane": 0},
    "micro": {"width": 1.8, "weight": 2, "speed": 0.95, "lane": 0},
    "suv": {"width": 1.95, "weight": 3, "speed": 1.0, "lane": 0},
    "pickup": {"width": 2.0, "weight": 2, "speed": 0.95, "lane": 0},
    "van": {"width": 2.0, "weight": 2, "speed": 0.9, "lane": -1},
    "ambulance": {"width": 2.2, "weight": 1, "speed": 0.95, "lane": 0},
    "taxi": {"width": 1.85, "weight": 2, "speed": 1.0, "lane": 0},
    "bus": {"width": 2.55, "weight": 1, "speed": 0.8, "lane": -1},
    "coach": {"width": 2.55, "weight": 1, "speed": 0.85, "lane": -1},
    "semi": {"width": 2.5, "weight": 1, "speed": 0.82, "lane": -1},
    "box": {"width": 2.45, "weight": 2, "speed": 0.8, "lane": -1},
    "police": {"width": 1.95, "heat": 3},
    "coupe": {"width": 1.85, "weight": 2, "speed": 1.05, "lane": 0},
    "wagon": {"width": 1.85, "weight": 2, "speed": 1.0, "lane": 0},
    "muscle": {"width": 1.9, "weight": 2, "speed": 1.05, "lane": 0},
    "sport": {"width": 1.9, "weight": 2, "speed": 1.1, "lane": 0},
    "limo": {"width": 1.95, "weight": 1, "speed": 0.95, "lane": 0},
    "mpv": {"width": 1.95, "weight": 2, "speed": 0.95, "lane": 0},
    "truck": {"width": 2.5, "weight": 1, "speed": 0.82, "lane": -1},
}


def gameplay(name):
    g = dict(CLASS[name.split("_")[0]])
    g.update({k: CARS[name][k] for k in ("width", "weight", "speed", "lane", "heat") if k in CARS[name]})
    return g
