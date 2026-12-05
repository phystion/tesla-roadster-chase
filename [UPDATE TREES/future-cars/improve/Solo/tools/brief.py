"""Print the key numbers of a checks_seat.py result.   python brief.py CHECKS.json"""
import json, sys

r = json.load(open(sys.argv[1]))


def seat_line(tag, s):
    pl = s["parts_least_distance"]
    return ("%-9s x%.4f top %.3f eye %s | head box thru %.3f into %.3f, round thru %.3f into %.3f | shoulders gap %.3f past %.3f %s"
            " | butt %.3f feet %.3f | least: %s%s") % (
        tag, s["scale"], s["head_top"], s["eye_at_face"], s["head_box"]["most_through_outside"], s["head_box"]["most_into_underside"],
        s["head_ellipsoid"]["most_through_outside"], s["head_ellipsoid"]["most_into_underside"],
        s["shoulders"]["least_gap_to_side_inside"], s["shoulders"]["most_past_outside"], s["shoulders"]["at"],
        s["seat_of_pants_into_what_is_under"]["most"], s["feet_into_floor"]["most"],
        ", ".join("%s %.3f/%.3f" % (k, v["to_shell"], v["to_everything"]) for k, v in pl.items()),
        (" | hands " + ", ".join("%s %.3f" % (k, v["off_grip"]) for k, v in s["hands"].items())) if s.get("hands") else "")


for key in ("seats_new", "seats_today_same_seat"):
    if key in r:
        print(key)
        for tag, s in r[key].items():
            print("  " + seat_line(tag, s))
if "yoke" in r:
    print("yoke", {k: r["yoke"][k] for k in ("points_inside_swept_solid", "least_gap", "swept_radius")}, "to driver body", r.get("yoke_to_driver_body"))
if "screen" in r:
    s = r["screen"]
    print("screen hidden %d, off normal %.1f, dist %.2f, reach 16x9 %.3f / 19.5x9 %.3f, rim rise %.1f, yoke swept in %s gap %s, bodies %s, passenger %s" % (
        s["hidden_from_eye"], s["deg_off_normal"], s["distance"], s["view"]["16x9"]["corners_reach"], s["view"]["19.5x9"]["corners_reach"],
        s["rim_rise_deg"], s.get("yoke_swept_points_inside"), s.get("yoke_swept_least_gap"), s.get("clear_of_seated_bodies"), s.get("from_passenger_eye")))
for k in ("road_new_pitch8", "road_new_pitch5", "road_new_pitch8_one_sided", "road_old_row_eye_pitch8", "road_old_row_eye_pitch5", "road_new_passenger_pitch8"):
    if k in r:
        print(k, r[k]["road"])
print("own line new", r.get("own_line_new"))
print("own line old", r.get("own_line_old_row_eye"))
for k in ("wheels_new_pieces", "wheels_new_pieces_at_arch_rise", "wheels_new_all", "wheels_old_all"):
    if k in r:
        print(k, r[k])
for k, v in r.get("outline", {}).items():
    print("outline", k, {kk: v[kk] for kk in ("samples", "moved", "largest")})
