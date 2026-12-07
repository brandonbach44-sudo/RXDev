"""Tune first-run prices so the median simulated player hits each minute target."""
import journey3, player_sim as P
T = [m for _, _, m in journey3.RUN1_TARGETS]
for it in range(4):
    P.PRICES, _ = journey3.simulate(verbose=False)
    meds, reb, reb_target = P.medians(200)
    prev_m, prev_t = 0, 0
    for k in range(8):
        got = meds[k] - prev_m; want = T[k] - prev_t
        journey3.RUN1_CAL[k] *= want / got
        prev_m, prev_t = meds[k], T[k]
    rb_got = reb - meds[7]; rb_want = reb_target - T[7]
    journey3.REBIRTH1_CAL *= rb_want / rb_got
    print(it, [round(m) for m in meds], round(reb), round(reb_target))
print("RUN1_CAL =", [round(c, 3) for c in journey3.RUN1_CAL])
print("REBIRTH1_CAL =", round(journey3.REBIRTH1_CAL, 3))
