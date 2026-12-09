"""ChargeSpot IoT Charger Simulator (IOT-1, IOT-3, CHG-2, CHG-3)."""

import argparse, json, os, time, urllib.error, urllib.request

URL = os.getenv("SUPABASE_URL", "https://scfazdesnfpormsruvmw.supabase.co").rstrip("/")
KEY = os.getenv("SUPABASE_PUBLISHABLE_KEY", "sb_publishable_Ss9Iofr0DIyaYhTPopcfBQ_rI1HCqnK")
SIM = os.getenv("CHARGESPOT_SIM_KEY", "CHARGESPOT_SIM_2026")


def send(charger_id, status, kwh=None, full=False, fault=None):
    body = json.dumps({
        "p_simulator_key": SIM,
        "p_charger_id": charger_id,
        "p_status": status,
        "p_kwh": kwh,
        "p_vehicle_full": full,
        "p_fault": fault,
    }).encode()
    req = urllib.request.Request(
        f"{URL}/rest/v1/rpc/rpc_charger_event",
        data=body,
        headers={"apikey": KEY, "Authorization": f"Bearer {KEY}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        raise SystemExit(f"HTTP {e.code}: {e.read().decode(errors='replace')}") from e


def main():
    p = argparse.ArgumentParser(description="ChargeSpot IoT Charger Simulator")
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("status", help="Set charger status")
    s.add_argument("charger_id", type=int)
    s.add_argument("status", choices=["Available", "Reserved", "Occupied", "OutOfService"])

    t = sub.add_parser("tick", help="Stream rising kWh readings")
    t.add_argument("charger_id", type=int)
    t.add_argument("--steps", type=int, default=4)
    t.add_argument("--step-kwh", type=float, default=5.0)
    t.add_argument("--interval", type=float, default=5.0)
    t.add_argument("--finish", action="store_true")

    f = sub.add_parser("fault", help="Send fault alert")
    f.add_argument("charger_id", type=int)
    f.add_argument("message")

    a = p.parse_args()
    if a.cmd == "status":
        print("OK:", send(a.charger_id, a.status))
    elif a.cmd == "fault":
        print("FAULT:", send(a.charger_id, "OutOfService", fault=a.message))
    else:
        for i in range(1, a.steps + 1):
            kwh = round(i * a.step_kwh, 3)
            full = a.finish and i == a.steps
            print(f"Tick {i}/{a.steps} ({kwh} kWh, full={full}):", send(a.charger_id, "Occupied", kwh=kwh, full=full))
            if i < a.steps:
                time.sleep(a.interval)


if __name__ == "__main__":
    main()
