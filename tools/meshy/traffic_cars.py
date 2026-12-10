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
    "coupe_rivo": {"slot": "g2_16", "desc": "Purple-blue fade 90s sports coupe", "length": 4.55, "blank": [F(-0.21, 0.19, 0.29, 0.51), R(-0.25, 0.26, 0.41, 0.56)], "lamps": {"body_diff": 0.22, "head": [F(-0.87, -0.31, 0.58, 0.74), F(0.30, 0.86, 0.58, 0.74)], "tail": [R(-0.77, -0.38, 0.78, 0.96), R(0.28, 0.75, 0.78, 0.96)]}},
    "coupe_stellan": {"slot": "g2_7", "desc": "Navy 60s fastback", "length": 4.65, "blank": [F(-0.17, 0.17, 0.63, 0.79), R(-0.12, 0.12, 0.66, 0.86)], "lamps": {"body_diff": 0.22, "tail": [R(-0.78, -0.35, 0.66, 0.87), R(0.35, 0.78, 0.66, 0.87)]}},
    "coupe_auron": {"slot": "t2_19", "desc": "White rally coupe with side stripes", "length": 4.35, "drop": "real model name printed on both plates, bonnet and boot, plus rally number decals down both flanks"},
    "coupe_brisa": {"slot": "t2_29", "desc": "Blue 80s coupe", "length": 4.6, "blank": [F(-0.10, 0.10, 0.50, 0.72), F(-0.21, 0.21, 0.33, 0.49), R(-0.10, 0.10, 0.75, 0.92), R(-0.31, 0.31, 0.61, 0.80), S(0.5, 1.0, 0.45, 0.64)]},
    "sedan_galen": {"slot": "t2_33", "desc": "Blue 70s sedan with a white roof", "length": 5.4, "blank": [F(-0.09, 0.09, 1.0, 1.17), R(-0.23, 0.25, 0.71, 0.94), S(-1.25, -0.85, 0.55, 0.72)], "lamps": {"body_diff": 0.22, "head": [F(-0.96, -0.40, 0.63, 0.91), F(0.39, 0.96, 0.63, 0.91)], "tail": [R(-0.96, -0.34, 0.75, 0.94), R(0.34, 0.98, 0.75, 0.94)]}},
    "coupe_caro": {"slot": "t2_37", "desc": "White 80s hatch coupe", "length": 4.3, "blank": [F(-0.09, 0.08, 0.57, 0.71), F(-0.31, 0.28, 0.27, 0.46), R(-0.30, 0.31, 0.54, 0.73), R(-0.07, 0.09, 0.75, 0.89)], "lamps": {"body_diff": 0.22, "tail": [R(-0.74, -0.38, 0.58, 0.78), R(0.36, 0.72, 0.58, 0.78)]}},
    "sedan_hollis": {"slot": "t2_42", "desc": "Olive 70s two-door saloon", "length": 4.2, "blank": [F(0.03, 0.41, 0.52, 0.63), F(-0.21, 0.21, 0.20, 0.39), R(-0.22, 0.20, 0.27, 0.46), R(-0.66, -0.37, 0.70, 0.80), S(-0.98, -0.22, 0.31, 0.50)], "lamps": {"body_diff": 0.22, "head": [F(-0.72, -0.44, 0.50, 0.68), F(0.42, 0.71, 0.50, 0.68)], "tail": [R(-0.74, -0.23, 0.56, 0.73), R(0.23, 0.74, 0.56, 0.73)]}},
    "sedan_ivra": {"slot": "t2_75", "desc": "Silver modern sports saloon", "length": 4.9, "drop": "decimates into shattered flat facets (body and glass) at every view"},
    "coupe_jessa": {"slot": "t2_88", "desc": "White classic two-door coupe", "length": 4.4, "blank": [R(-0.16, 0.16, 0.63, 0.82)], "lamps": {"head": [F(-0.81, -0.40, 0.57, 0.74), F(0.40, 0.78, 0.57, 0.74)], "tail": [R(-0.82, -0.50, 0.64, 0.83), R(0.50, 0.82, 0.64, 0.83)]}},
    "coupe_kendal": {"slot": "t2_95", "desc": "Blue 70s sports coupe", "length": 4.3, "blank": [F(-0.18, 0.18, 0.62, 0.76), F(-0.34, 0.32, 0.38, 0.53), R(-0.30, 0.32, 0.61, 0.90), R(-0.16, 0.17, 0.36, 0.51), R(0.17, 0.39, 1.28, 1.41)], "lamps": {"body_diff": 0.22, "head": [F(-0.80, -0.40, 0.58, 0.78), F(0.40, 0.79, 0.58, 0.78)], "tail": [R(-0.82, -0.33, 0.71, 0.95), R(0.33, 0.82, 0.71, 0.95)]}},
    "sedan_lorne": {"slot": "t2_102", "desc": "Coral 50s saloon", "length": 5.0, "drop": "the download in this slot was another post's file (triangle count did not match the task); re-downloaded later"},
    "coupe_mabry": {"slot": "t2_119", "desc": "Black 80s grand coupe", "length": 4.75, "lamps": {"body_diff": 0.22, "head": [F(-0.73, -0.36, 0.41, 0.55), F(0.36, 0.73, 0.41, 0.55)], "tail": [R(-0.81, -0.13, 0.44, 0.64), R(0.13, 0.81, 0.44, 0.64)]}},
    "coupe_nadia": {"slot": "t2_124", "desc": "Dark green vintage coupe", "length": 4.2, "blank": [F(-0.09, 0.10, 0.51, 0.68), F(-0.30, 0.30, 0.32, 0.49), R(-0.09, 0.09, 0.84, 1.03), R(-0.31, 0.32, 0.66, 0.85), R(-0.20, 0.22, 0.38, 0.55)], "lamps": {"body_diff": 0.22, "head": [F(-0.68, -0.27, 0.51, 0.68), F(0.27, 0.68, 0.51, 0.68)], "tail": [R(-0.77, -0.33, 0.68, 0.92), R(0.33, 0.76, 0.68, 0.92)]}},
    "coupe_orla": {"slot": "t2_244", "desc": "Teal 60s hardtop coupe", "length": 4.6, "blank": [F(-0.14, 0.12, 0.55, 0.82), F(-0.33, 0.32, 0.38, 0.52), R(-0.12, 0.12, 0.68, 0.89)], "lamps": {"body_diff": 0.22, "head": [F(-0.86, -0.56, 0.50, 0.92), F(0.57, 0.88, 0.50, 0.92)], "tail": [R(-0.78, -0.25, 0.66, 0.82), R(0.26, 0.81, 0.66, 0.82)]}, "drop": "three-pointed-star maker emblem modelled into the grille (3D, survives the repaint)"},
    "wagon_pember": {"slot": "t2_245", "desc": "Blue and white 70s estate", "length": 4.8, "drop": "toy proportions (2.5 m wide, 2 m tall at 4.8 m long) and a noisy fur-like texture on every panel"},
    "sedan_quinlan": {"slot": "t2_285", "desc": "Bright blue lowered saloon", "length": 4.6, "blank": [F(-0.28, 0.29, 0.31, 0.48), R(-0.29, 0.32, 0.39, 0.65)], "lamps": {"body_diff": 0.22, "head": [F(-0.83, -0.40, 0.54, 0.68), F(0.38, 0.80, 0.54, 0.68)], "tail": [R(-0.79, -0.30, 0.67, 0.83), R(0.30, 0.79, 0.67, 0.83)]}},
    "hatch_rook": {"slot": "t2_310", "desc": "Blue compact hatchback", "length": 4.2, "blank": [F(-0.17, 0.15, 0.47, 0.66), R(-0.08, 0.09, 0.85, 0.97)], "lamps": {"body_diff": 0.22, "head": [F(-0.78, -0.42, 0.54, 0.76), F(0.42, 0.76, 0.54, 0.76)], "tail": [R(-0.79, -0.48, 0.61, 0.94), R(0.48, 0.76, 0.61, 0.94)]}, "drop": "jagged white blotches across the windscreen and a red smear on the tail at close range"},
    "sedan_sable": {"slot": "t2_325", "desc": "Small 60s rear-engine saloon", "length": 3.8, "blank": [F(0.05, 0.27, 0.57, 0.69), R(-0.36, 0.09, 0.70, 0.83, (0.86, 0.86, 0.86)), R(-0.29, 0.32, 0.53, 0.71)], "lamps": {"body_diff": 0.22, "head": [F(-0.65, -0.29, 0.54, 0.78), F(0.29, 0.65, 0.54, 0.78)], "tail": [R(-0.66, -0.42, 0.53, 0.80), R(0.43, 0.66, 0.53, 0.80)]}},
    "hatch_tilly": {"slot": "t2_342", "desc": "Silver hot hatch", "length": 4.1, "blank": [F(-0.13, 0.15, 0.54, 0.72), R(-0.37, 0.38, 0.73, 0.89)], "lamps": {"body_diff": 0.22, "head": [F(-0.84, -0.45, 0.69, 0.91), F(0.43, 0.82, 0.69, 0.91)], "tail": [R(-0.81, -0.45, 0.87, 1.09), R(0.46, 0.82, 0.87, 1.09)]}, "drop": "crumpled bonnet and faceted, shattered-looking glass at close range"},
    "police_wagon_ulric": {"slot": "t2_391", "desc": "Black police estate", "length": 4.9, "police": True, "heat": 4, "tris": 22000, "blank": [F(-0.50, 0.44, 0.70, 1.10, (0.02, 0.02, 0.025)), F(-0.12, 0.12, 0.53, 0.77, (0.02, 0.02, 0.025)), F(-0.31, 0.30, 0.37, 0.55, (0.02, 0.02, 0.025)), R(-0.33, 0.33, 0.49, 1.12, (0.02, 0.02, 0.025)), (-0.4, 0.4, 0.1, 2.5, 1.3, 1.8, (0.02, 0.02, 0.025)), (-0.7, 0.7, -1.6, 0.3, 0.8, 1.45, (0.02, 0.02, 0.025)), R(-0.45, 0.45, 1.1, 1.5, (0.02, 0.02, 0.025))], "lamps": {"body_diff": 0.22, "head": [F(-0.89, -0.46, 0.65, 0.82), F(0.46, 0.89, 0.65, 0.82)], "tail": [R(-0.83, -0.34, 0.80, 0.99), R(0.34, 0.83, 0.80, 0.99)]}, "drop": "red emissive shapes on the bonnet at the windscreen base survive blanking (modelled dash strobe); reads as floating red triangles up close"},
    "wagon_vesna": {"slot": "t2_417", "desc": "White sport estate", "length": 4.9, "drop": "white smears over the paint and ragged black flaps at every wheel arch after decimation"},
    "wagon_wylde": {"slot": "t2_423", "desc": "Blue compact estate", "length": 4.3, "blank": [R(-0.49, 0.33, 0.72, 0.93)], "lamps": {"body_diff": 0.22, "head": [F(-0.76, -0.42, 0.66, 0.83), F(0.42, 0.76, 0.66, 0.83)], "tail": [R(-0.77, -0.55, 0.85, 1.09), R(0.56, 0.77, 0.85, 1.09)]}},
    "suv_yarrow": {"slot": "t2_440", "desc": "Yellow off-road SUV", "length": 4.8, "blank": [F(-0.20, 0.20, 0.95, 1.16), R(-0.33, 0.33, 0.97, 1.17)], "lamps": {"body_diff": 0.22, "head": [F(-0.91, -0.51, 0.98, 1.16), F(0.51, 0.88, 0.98, 1.16)], "tail": [R(-0.90, -0.68, 0.94, 1.26), R(0.68, 0.90, 0.94, 1.26)]}},
    "coach_zenith": {"slot": "t2_443", "desc": "White intercity coach", "length": 12.0, "tris": 34000, "drop": "smeared, wavy livery and a lumpy roof at close range; front lettering over the grille"},
    "wagon_abner": {"slot": "t2_446", "desc": "White luxury estate", "length": 5.0, "blank": [F(-0.12, 0.12, 0.78, 0.86, (0.85, 0.86, 0.87)), F(-0.29, 0.30, 0.31, 0.47), R(-0.26, 0.34, 0.77, 0.92)], "lamps": {"body_diff": 0.22, "head": [F(-0.82, -0.41, 0.64, 0.85), F(0.42, 0.82, 0.64, 0.85)], "tail": [R(-0.83, -0.25, 0.77, 1.03), R(0.30, 0.83, 0.77, 1.03)]}},
    "wagon_brede": {"slot": "t2_452", "desc": "White compact estate", "length": 4.2, "blank": [F(-0.18, 0.15, 0.22, 0.35), F(-0.17, 0.12, 1.10, 1.21), F(-0.10, 0.10, 0.42, 0.59), R(-0.05, 0.15, 0.80, 0.92, (0.85, 0.86, 0.87)), R(-0.23, 0.25, 0.45, 0.59, (0.85, 0.86, 0.87)), S(0.26, 0.75, 0.25, 0.46, (0.85, 0.86, 0.87))], "lamps": {"body_diff": 0.22, "head": [F(-0.73, -0.31, 0.37, 0.57), F(0.31, 0.73, 0.37, 0.57)], "tail": [R(-0.74, -0.55, 0.45, 0.81), R(0.55, 0.74, 0.45, 0.81)]}},
    "semi_cobalt": {"slot": "t2_463", "desc": "Blue and white tractor unit", "length": 6.4, "tris": 34000, "drop": "broken chassis: torn red/brown smears on the frame, cab interior seen through a hole in the windscreen"},
    "wagon_dorran": {"slot": "t2_488", "desc": "Light blue classic estate", "length": 4.8, "drop": "low-poly source: windows and nose break into torn white/black facets at close range"},
    "wagon_eskel": {"slot": "t2_505", "desc": "Red 90s estate", "length": 4.5, "drop": "baked ground plate / scenery around the car (10 m wide bounding box)"},
    "mpv_faro": {"slot": "t2_522", "desc": "White people carrier", "length": 4.7, "drop": "smeared paint and torn tail-light shards after decimation; the rear lamps read as red splinters"},
    "van_gilly": {"slot": "t2_523", "desc": "Light blue compact van", "length": 4.5, "blank": [F(-0.15, 0.15, 1.06, 1.18), F(-0.25, 0.26, 0.68, 0.84), R(-0.19, 0.22, 0.60, 0.72)], "lamps": {"body_diff": 0.22, "head": [F(-0.91, -0.38, 0.86, 1.10), F(0.38, 0.92, 0.86, 1.10)], "tail": [R(-0.92, -0.51, 0.89, 1.08), R(0.52, 0.93, 0.89, 1.08)]}, "drop": "faceted, crumpled rear quarter and black shards at the rear bumper at close range"},
    "mpv_harte": {"slot": "t2_524", "desc": "Maroon family minivan", "length": 5.0, "blank": [F(-0.14, 0.14, 0.63, 0.84), R(-0.45, 0.39, 0.98, 1.11)], "lamps": {"body_diff": 0.22, "head": [F(-0.88, -0.47, 0.64, 0.84), F(0.47, 0.86, 0.64, 0.84)], "tail": [R(-0.91, -0.72, 0.74, 1.08), R(0.71, 0.91, 0.74, 1.08)]}},
    "wagon_isolde": {"slot": "t2_525", "desc": "Lime green estate", "length": 4.7, "drop": "texture reads as a green/brown camouflage mess (lime glass, brown bonnet) under any light"},
    "tow_bram": {"slot": "t3_2", "desc": "Yellow heavy wrecker", "length": 9.4, "tris": 32000, "wheel_r": 0.52},
    "tow_corra": {"slot": "t3_14", "desc": "Orange recovery truck", "length": 8.0, "tris": 30000, "wheel_r": 0.45, "yaw": 180.0},
    "fire_dunmore": {"slot": "t3_33", "desc": "Red six-wheel airport fire tender", "length": 9.6, "tris": 32000, "wheel_r": 0.55},
    "fire_ember": {"slot": "t3_35", "desc": "Red pumper fire engine", "length": 10.2, "tris": 32000, "wheel_r": 0.52, "width_scale": 0.93},
    "fire_fallon": {"slot": "t3_38", "desc": "Red rescue fire truck", "length": 9.0, "tris": 32000, "wheel_r": 0.52, "width_scale": 0.93},
    "fire_garrow": {"slot": "t3_39", "desc": "Red and cream fire engine", "length": 10.0, "tris": 32000, "wheel_r": 0.52, "width_scale": 0.86, "height_scale": 0.9},
    "fire_hadley": {"slot": "t3_89", "desc": "Red crew-cab brush fire truck", "length": 7.6, "tris": 30000, "wheel_r": 0.5, "width_scale": 0.88},
    "ambulance_ivo": {"slot": "t3_110", "desc": "White and red box ambulance", "length": 6.8, "tris": 28000, "wheel_r": 0.42, "width_scale": 0.86, "drop": "livery decimates into red smears with half-legible lettering on every side"},
    "fire_islay": {"slot": "t3_93", "desc": "Red rescue pumper", "length": 9.4, "tris": 32000, "wheel_r": 0.52, "drop": "white smears across the body sides and roof"},
    "fire_jura": {"slot": "t3_52", "desc": "Blue and white fire engine", "length": 10.0, "tris": 32000, "wheel_r": 0.52, "width_scale": 0.85, "axles": [-2.61, 2.78]},
    "tanker_kelso": {"slot": "t3_151", "desc": "White water tanker truck", "length": 9.0, "tris": 30000, "wheel_r": 0.5, "width_scale": 0.75, "height_scale": 0.92},
    "tanker_lomond": {"slot": "t3_158", "desc": "Blue tanker truck", "length": 9.0, "tris": 30000, "wheel_r": 0.5, "width_scale": 0.92, "height_scale": 0.96},
    "flat_morven": {"slot": "t3_194", "desc": "Dark grey dropside truck", "length": 8.0, "tris": 30000, "wheel_r": 0.5, "width_scale": 0.74, "blank": [F(-0.22, 0.22, 1.45, 1.72), F(-0.36, 0.3, 0.32, 0.57)], "lamps": {"tail": [R(-0.95, -0.2, 1.12, 1.4), R(0.2, 0.95, 1.12, 1.4)]}},
    "flat_nairn": {"slot": "t3_195", "desc": "White flatbed utility truck", "length": 7.0, "tris": 28000, "wheel_r": 0.42, "blank": [F(-0.38, 0.2, 1.08, 1.24), F(-0.3, 0.16, 0.47, 0.7), S(-2.8, -2.2, 0.95, 1.62, (0.9, 0.9, 0.9)), S(-3.15, -2.8, 0.5, 1.02, (0.9, 0.9, 0.9))]},
    "flat_oban": {"slot": "t3_201", "desc": "White light dropside truck", "length": 6.2, "tris": 26000, "wheel_r": 0.38, "width_scale": 0.97},
    "flat_pladda": {"slot": "t3_205", "desc": "Red stake-bed truck", "length": 8.0, "tris": 28000, "wheel_r": 0.5, "width_scale": 0.76, "height_scale": 0.86},
    "box_quarry": {"slot": "t3_214", "desc": "White box truck", "length": 8.5, "tris": 26000, "wheel_r": 0.5, "width_scale": 0.85, "height_scale": 0.94, "axles": [-3.27, 1.44, 2.28], "blank": [F(-0.5, 0.55, 0.55, 0.85, (0.85, 0.85, 0.86))], "lamps": {"body_diff": 0.18, "head": [F(-1.0, -0.5, 0.7, 1.1), F(0.5, 1.0, 0.7, 1.1)], "tail": [R(-1.15, -0.6, 0.75, 1.15), R(0.6, 1.15, 0.75, 1.15)]}},
    "camper_rhona": {"slot": "t3_253", "desc": "Pale blue panel-van camper", "length": 6.0, "tris": 24000, "wheel_r": 0.36, "width_scale": 0.84, "height_scale": 0.93, "blank": [F(-0.35, 0.35, 0.42, 0.68), F(-0.14, 0.14, 1.05, 1.3, (0.62, 0.72, 0.75)), R(0.1, 0.8, 0.75, 1.12, (0.62, 0.72, 0.75))]},
    "police_sedan_sheriff": {"slot": "t3_290", "desc": "Black and white eighties sheriff sedan", "length": 5.3, "tris": 22000, "police": True, "heat": 3, "blank": [F(-0.45, 0.36, 0.68, 0.83, (0.85, 0.85, 0.86)), F(-0.07, 0.07, 0.87, 1.0, (0.03, 0.03, 0.035)), R(-0.37, 0.5, 0.32, 0.53, (0.85, 0.85, 0.86))]},
    "police_sedan_city": {"slot": "t3_291", "desc": "White city police sedan", "length": 5.3, "tris": 22000, "police": True, "heat": 3, "blank": [R(-0.32, 0.38, 0.66, 0.87, (0.86, 0.86, 0.87)), R(-0.07, 0.07, 0.86, 0.98, (0.86, 0.86, 0.87))], "lamps": {"head": [F(-0.97, -0.45, 0.58, 0.78), F(0.37, 0.88, 0.58, 0.78)], "tail": [R(-0.86, -0.42, 0.68, 0.89), R(0.5, 0.94, 0.68, 0.89)]}},
    "sedan_arden": {"slot": "t3_452", "desc": "Pale blue seventies saloon", "length": 4.3, "blank": [F(-0.34, 0.26, 0.32, 0.5), F(-0.12, 0.04, 0.6, 0.78), R(-0.26, 0.33, 0.38, 0.55), R(-0.03, 0.11, 0.6, 0.78)]},
    "sedan_bellow": {"slot": "t3_453", "desc": "White nineties saloon", "length": 4.85, "blank": [F(-0.25, 0.13, 0.37, 0.56), F(-0.12, 0.02, 0.65, 0.77), R(-0.2, 0.3, 0.73, 0.92), R(-0.03, 0.13, 0.9, 1.02)], "lamps": {"tail": [R(0.37, 0.86, 0.73, 0.92), R(-0.78, -0.27, 0.73, 0.92)]}},
    "sedan_cairn": {"slot": "t3_456", "desc": "Red eighties saloon", "length": 4.4, "blank": [F(-0.49, -0.14, 0.22, 0.41), F(-0.05, 0.12, 0.55, 0.66), F(-0.6, -0.25, 0.86, 1.0, (0.12, 0.12, 0.14)), F(0.2, 0.55, 0.86, 1.0, (0.12, 0.12, 0.14)), R(-0.28, 0.35, 0.6, 0.8)], "lamps": {"head": [F(-0.82, -0.3, 0.5, 0.7), F(0.28, 0.78, 0.5, 0.7)]}},
    "sedan_delph": {"slot": "t3_457", "desc": "White modern fastback saloon", "length": 4.8, "blank": [R(-0.22, 0.3, 0.78, 0.95)], "lamps": {"head": [F(-0.95, -0.55, 0.68, 0.84), F(0.45, 0.87, 0.68, 0.84)]}},
    "sedan_eyre": {"slot": "t3_458", "desc": "Dark green seventies limousine", "length": 6.0, "tris": 22000, "blank": [F(-0.33, 0.22, 0.33, 0.5), F(0.05, 0.28, 0.7, 0.8), F(-0.1, 0.02, 1.02, 1.14), R(-0.22, 0.31, 0.69, 0.84), R(-0.02, 0.1, 0.92, 1.03), R(0.65, 0.9, 0.88, 0.98), R(-0.85, -0.6, 0.88, 0.98)]},
    "sedan_fenwick": {"slot": "t3_470", "desc": "White seventies saloon", "length": 4.4, "blank": [F(-0.34, 0.24, 0.34, 0.51), F(-0.1, 0.03, 0.64, 0.74), R(-0.26, 0.33, 0.62, 0.81), R(0.46, 0.66, 1.1, 1.2)], "lamps": {"head": [F(-0.8, -0.3, 0.58, 0.8), F(0.3, 0.8, 0.58, 0.8)], "tail": [R(0.38, 0.8, 0.62, 0.8), R(-0.8, -0.3, 0.62, 0.8)]}},
    "sedan_gorran": {"slot": "t3_480", "desc": "Grey-blue fifties saloon", "length": 4.8, "blank": [F(-0.26, 0.18, 0.31, 0.49), F(-0.16, 0.08, 0.55, 0.8), F(-0.06, 0.02, 0.87, 1.0), R(-0.21, 0.22, 0.34, 0.52), R(-0.03, 0.09, 0.64, 0.81)], "lamps": {"tail": [R(0.6, 0.85, 0.55, 0.92), R(-0.85, -0.6, 0.55, 0.92)]}},
    "sedan_hythe": {"slot": "t3_481", "desc": "Red seventies saloon", "length": 4.1, "blank": [F(-0.3, 0.22, 0.35, 0.52), F(-0.1, 0.03, 0.68, 0.8), R(-0.15, 0.21, 0.68, 0.8)]},
    "sedan_ilsley": {"slot": "t3_490", "desc": "Silver modern saloon", "length": 4.7, "blank": [F(-0.28, 0.19, 0.33, 0.55), F(-0.14, 0.03, 0.58, 0.74), R(-0.2, 0.29, 0.73, 0.92), R(-0.03, 0.12, 0.94, 1.07)], "lamps": {"head": [F(-0.95, -0.45, 0.62, 0.8), F(0.4, 0.9, 0.62, 0.8)]}},
    "police_sedan_check": {"slot": "t3_325", "desc": "Yellow and blue chequered patrol saloon", "length": 4.7, "tris": 22000, "police": True, "heat": 4, "blank": [F(-0.33, 0.22, 0.41, 0.6), F(-0.08, 0.02, 0.73, 0.82), R(-0.2, 0.32, 0.73, 0.91), R(-0.02, 0.1, 0.92, 1.0)]},
    "sedan_jarrow": {"slot": "t3_504", "desc": "White seventies box saloon", "length": 4.2, "blank": [R(-0.2, 0.33, 0.76, 0.96)], "lamps": {"head": [F(-0.86, -0.59, 0.65, 0.83), F(0.51, 0.77, 0.65, 0.83)], "tail": [R(0.36, 0.8, 0.77, 0.95), R(-0.69, -0.25, 0.77, 0.95)]}},
    "sedan_kenmore": {"slot": "t3_530", "desc": "Red seventies saloon with chrome", "length": 4.6, "blank": [F(-0.35, 0.27, 0.31, 0.47), R(-0.25, 0.36, 0.78, 0.95)]},
    "sedan_lunan": {"slot": "t3_536", "desc": "Turquoise seventies saloon", "length": 4.1, "blank": [F(-0.35, 0.26, 0.43, 0.55), F(-0.06, 0.03, 0.73, 0.83), R(-0.14, 0.23, 0.69, 0.82)], "lamps": {"tail": [R(0.28, 0.78, 0.7, 0.81), R(-0.69, -0.19, 0.7, 0.81)]}},
    "suv_maree": {"slot": "t3_543", "desc": "Red compact SUV", "length": 4.1, "tris": 22000, "blank": [R(-0.22, 0.3, 0.83, 0.99), R(-0.08, 0.08, 1.12, 1.28)], "drop": "white paper sticker baked into the windscreen; blanking it spills dark wedges onto the bonnet"},
    "suv_nevis": {"slot": "t3_546", "desc": "Light blue boxy off-roader", "length": 4.2, "tris": 22000, "blank": [F(-0.1, 0.1, 0.88, 1.0)], "lamps": {"head": [F(-0.78, -0.41, 0.86, 1.03), F(0.32, 0.67, 0.86, 1.03)], "tail": [R(0.74, 0.9, 0.83, 1.14), R(-0.82, -0.65, 0.83, 1.14)]}},
    "suv_orrick": {"slot": "t3_550", "desc": "Red crossover", "length": 4.6, "tris": 22000, "drop": "rear hatch decimates into white blotches with red sawtooth teeth; winged maker emblem on the grille"},
    "suv_pentland": {"slot": "t3_551", "desc": "Pale blue compact crossover", "length": 4.4, "tris": 22000, "drop": "tail lamps decimate into white with red sawtooth shards; lettered grille strip"},
    "suv_quoich": {"slot": "t3_561", "desc": "White compact crossover", "length": 4.3, "tris": 22000, "blank": [F(-0.31, 0.2, 0.59, 0.73), R(-0.12, 0.21, 0.56, 0.67)], "drop": "black smear stripe down the front door and fender"},
    "suv_rannoch": {"slot": "t3_568", "desc": "White luxury SUV", "length": 4.9, "tris": 22000, "drop": "tail light bar decimates into red sawtooth shards over white"},
    "police_sedan_trooper": {"slot": "t3_320", "desc": "White eighties state trooper sedan", "length": 5.3, "tris": 22000, "police": True, "heat": 3},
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
    "fire": {"width": 2.5, "weight": 1, "speed": 0.9, "lane": -1},
    "tow": {"width": 2.45, "weight": 1, "speed": 0.85, "lane": -1},
    "flat": {"width": 2.4, "weight": 2, "speed": 0.85, "lane": -1},
    "tanker": {"width": 2.5, "weight": 1, "speed": 0.82, "lane": -1},
    "camper": {"width": 2.2, "weight": 1, "speed": 0.85, "lane": -1},
}


def gameplay(name):
    g = dict(CLASS[name.split("_")[0]])
    g.update({k: CARS[name][k] for k in ("width", "weight", "speed", "lane", "heat") if k in CARS[name]})
    return g
