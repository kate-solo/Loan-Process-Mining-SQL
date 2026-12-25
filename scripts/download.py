"""Download the BPI Challenge 2017 event log (30 MB), flatten the XES file to two Parquet tables, delete the raw file."""
import csv
import gzip
import pathlib
import subprocess
import xml.etree.ElementTree as ET

import duckdb

URL = ("https://data.4tu.nl/file/34c3f44b-3101-4ea9-8281-e38905c68b8d/"
       "f3aec4f7-d52c-4217-82f4-57d719a8298c")
DATA = pathlib.Path(__file__).resolve().parents[1] / "data"
RAW = DATA / "raw"
APPLICATION = ["concept:name", "ApplicationType", "LoanGoal", "RequestedAmount"]
EVENT = ["EventID", "OfferID", "concept:name", "lifecycle:transition", "time:timestamp", "org:resource",
         "OfferedAmount", "NumberOfTerms", "MonthlyCost", "CreditScore", "Accepted", "Selected"]


def attributes(node):
    return {child.get("key"): child.get("value") for child in node if child.get("key")}


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    xes = RAW / "log.xes.gz"
    if not xes.exists():
        subprocess.run(["curl", "-fsSL", URL, "-o", str(xes)], check=True)

    with gzip.open(xes) as src, open(RAW / "applications.csv", "w", newline="") as a, open(RAW / "events.csv", "w", newline="") as e:
        applications, events = csv.writer(a), csv.writer(e)
        applications.writerow(["application_id", "application_type", "loan_goal", "requested_amount"])
        events.writerow(["application_id", "event_no", "event_id", "offer_id", "activity", "transition", "event_at", "resource",
                         "offered_amount", "number_of_terms", "monthly_cost", "credit_score", "accepted", "selected"])
        for _, node in ET.iterparse(src):
            if node.tag.split("}")[-1] != "trace":
                continue
            case = attributes(node)
            applications.writerow([case.get(k) for k in APPLICATION])
            rows = [attributes(ev) for ev in node if ev.tag.split("}")[-1] == "event"]
            for number, row in enumerate(rows, 1):
                events.writerow([case["concept:name"], number, *[row.get(k) for k in EVENT]])
            node.clear()

    con = duckdb.connect()
    con.execute("set memory_limit='1500MB'")
    for table in ("applications", "events"):
        con.execute(f"copy (from read_csv('{RAW}/{table}.csv', header=true, sample_size=-1)) "
                    f"to '{DATA}/{table}.parquet' (compression zstd)")
    for file in RAW.iterdir():
        file.unlink()


if __name__ == "__main__":
    main()
