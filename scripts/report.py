"""Export the results to results/*.json, draw the chart and fill the numbers into README.md. All maths lives in the SQL models."""
import json
import pathlib

import duckdb
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

ROOT = pathlib.Path(__file__).resolve().parents[1]
con = duckdb.connect(str(ROOT / "loan.duckdb"), read_only=True)


def rows(sql):
    cur = con.execute(sql)
    names = [d[0] for d in cur.description]
    return [dict(zip(names, r)) for r in cur.fetchall()]


def save(name, data):
    (ROOT / "results" / name).write_text(json.dumps(data, indent=2, default=float) + "\n")


split = rows("from time_split")[0]
stages = rows("from time_by_stage order by stage_no")
paths = rows("from common_paths where path_rank <= 15 order by path_rank")
loop = rows("from missing_document_loop order by times_sent_back")
silence = rows("from silence_after_offer order by day_no")
delay = rows("from early_delay_and_cancellation order by speed_fifth")
chance = rows("""select quantile_cont(gap_slowest_minus_fastest, 0.025) as low, quantile_cont(gap_slowest_minus_fastest, 0.975) as high,
                 count(*) as repeats from delay_random_check""")[0]
outcomes = rows("from duration_by_outcome order by outcome")
items = rows("from open_work_item_duration order by activity")
totals = rows("""select (select count(*) from stg_applications) as applications, (select count(*) from stg_events) as events,
                 (select count(*) from stg_events where activity = 'O_Create Offer') as offers,
                 (select count(*) from fct_status_period where status = 'A_Incomplete') as times_sent_back,
                 (select count(*) from common_paths) as paths,
                 (select avg((offers > 1)::int) from dim_application) as more_than_one_offer""")[0]
save("time.json", {"split": split, "stages": stages})
save("paths.json", paths)
save("missing_document_loop.json", loop)
save("silence_after_offer.json", silence)
save("early_delay.json", {"by_speed": delay, "gaps_by_chance": chance})
save("checks.json", {"totals": totals, "duration_by_outcome": outcomes, "open_work_item_duration": items})

day = {r["day_no"]: r for r in silence}
out = {r["outcome"]: r for r in outcomes}
item = {r["activity"]: r["avg_open_days"] for r in items}
checked = sum(r["applications"] for r in loop)
sent_back = sum(r["applications"] for r in loop if r["times_sent_back"] > 0)
p = lambda x, d=0: f"{100 * x:.{d}f}%"
n = lambda x: f"{x:,.0f}"
values = {
    "waiting": p(split["waiting_share"], 1), "on_customer": p(split["waiting_on_customer_share"]), "on_bank": p(split["waiting_on_bank_share"]),
    "work_minutes": n(split["work_minutes_per_application"]), "days": f"{split['days_per_application']:.1f}",
    "waiting_40": p(split["waiting_share_in_a_40_hour_week"], 1),
    "bank_days": f"{split['days_per_application'] * split['waiting_share'] * split['waiting_on_bank_share']:.1f}",
    "fast_cancel": p(delay[0]["cancelled_share"], 1), "slow_cancel": p(delay[4]["cancelled_share"], 1),
    "fast_days": f"{delay[0]['typical_days_to_offer']:.1f}", "slow_days": f"{delay[4]['typical_days_to_offer']:.1f}",
    "gap": f"{100 * (delay[4]['cancelled_share'] - delay[0]['cancelled_share']):.1f}",
    "chance_low": f"{100 * chance['low']:.1f}", "chance_high": f"+{100 * chance['high']:.1f}",
    "day30": n(day[30]["cancelled_on_this_day"]), "cancelled": n(out["cancelled"]["applications"]),
    "replies_10": p(day[10]["share_of_replies_received"]), "back_7": p(day[7]["chance_to_come_back"]),
    "back_14": p(day[14]["chance_to_come_back"]), "back_21": p(day[21]["chance_to_come_back"]),
    "sent_back": p(sent_back / checked), "round_days": f"{loop[1]['avg_days_waiting_for_documents']:.0f}",
    "granted_0": p(loop[0]["granted_share"]), "granted_2": p(loop[2]["granted_share"]),
    "paths": n(totals["paths"]), "top_paths": p(paths[6]["running_share"]),
    "applications": n(totals["applications"]), "events": n(totals["events"]), "offers": n(totals["offers"]),
    "multi_offer": p(totals["more_than_one_offer"]),
    "med_all": f"{out['all applications']['median_days']:.1f}", "med_granted": f"{out['loan granted']['median_days']:.1f}",
    "med_denied": f"{out['denied by the bank']['median_days']:.1f}", "med_cancelled": f"{out['cancelled']['median_days']:.1f}",
    "mean_granted": f"{out['loan granted']['mean_days']:.0f}", "mean_cancelled": f"{out['cancelled']['mean_days']:.0f}",
    "kpmg_offer": f"{item['W_Call after offers']:.2f}", "kpmg_validate": f"{item['W_Validate application']:.2f}",
}
readme = (ROOT / "docs" / "README.template.md").read_text()
for key, value in values.items():
    readme = readme.replace("{{" + key + "}}", value)
assert "{{" not in readme, "unfilled placeholder in README"
(ROOT / "README.md").write_text(readme)

INK, SOFT, BLUE, ORANGE = "#191919", "#666666", "#257de0", "#f47230"
colour = {"bank": BLUE, "customer": ORANGE}
shown = [s for s in stages if s["stage_no"] < 6]
plt.rcParams.update({"font.family": ["Helvetica Neue", "Arial", "DejaVu Sans"], "font.size": 12})
fig, ax = plt.subplots(figsize=(9.6, 3.9))
y = range(len(shown))[::-1]
ax.barh(list(y), [s["days_per_application"] for s in shown], height=0.52, color=[colour[s["waiting_for"]] for s in shown])
for pos, s in zip(y, shown):
    ax.text(s["days_per_application"] + 0.2, pos, f"{s['days_per_application']:.1f} days", va="center", color=INK, fontweight="bold")
    ax.text(s["days_per_application"] + (3.3 if s["days_per_application"] >= 10 else 2.75), pos, f"{s['work_minutes_per_application']:.0f} min of work", va="center", color=SOFT)
ax.set_yticks(list(y), [s["stage"] for s in shown], color=INK)
ax.set_xticks([])
ax.set_xlim(0, 22)
ax.tick_params(length=0)
for side in ("top", "right", "bottom"):
    ax.spines[side].set_visible(False)
ax.spines["left"].set_color("#d9d9d9")
ax.set_title("Average time per application in each stage", loc="left", color=INK, fontsize=13)
ax.legend(handles=[Patch(color=ORANGE, label="Waiting for the customer"), Patch(color=BLUE, label="Waiting for the bank")],
          loc="lower right", frameon=False, labelcolor=INK)
fig.tight_layout()
fig.savefig(ROOT / "docs" / "stages.png", dpi=170, facecolor="white")
print(json.dumps(values, indent=1))
