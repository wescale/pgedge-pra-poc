"""POC pgEdge — application de test lecture/écriture.

Chaque région héberge une instance de cette app, connectée au node pgEdge
local en mTLS (certificat client de l'utilisateur managé "app").
Elle permet d'injecter des messages et de visualiser ce que le node local
voit — donc d'observer la réplication active-active en quasi temps réel.
"""

import os
from datetime import timezone

import psycopg
from flask import Flask, jsonify, render_template_string, request

REGION = os.environ.get("REGION", "unknown")
DSN = os.environ.get(
    "PG_DSN",
    "host=pgedge-n1-rw port=5432 dbname=app user=app "
    "sslmode=verify-ca "
    "sslcert=/certs/tls.crt sslkey=/certs/tls.key sslrootcert=/certs/ca.crt",
)

app = Flask(__name__)

PAGE = """
<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>pgEdge PRA POC — {{ region }}</title>
<style>
  :root { --accent: {{ '#2563eb' if region == 'region-a' else '#d97706' }}; }
  body { font-family: ui-sans-serif, system-ui, sans-serif; margin: 0;
         background: #0f172a; color: #e2e8f0; }
  header { background: var(--accent); padding: 1rem 2rem; }
  header h1 { margin: 0; font-size: 1.2rem; color: #fff; }
  main { max-width: 760px; margin: 2rem auto; padding: 0 1rem; }
  .meta { font-size: .85rem; color: #94a3b8; margin-bottom: 1.5rem; }
  form { display: flex; gap: .5rem; margin-bottom: 2rem; }
  input[type=text] { flex: 1; padding: .6rem .8rem; border-radius: .5rem;
         border: 1px solid #334155; background: #1e293b; color: #e2e8f0; }
  button { padding: .6rem 1.2rem; border: 0; border-radius: .5rem;
         background: var(--accent); color: #fff; cursor: pointer; }
  table { width: 100%; border-collapse: collapse; font-size: .9rem; }
  th, td { text-align: left; padding: .5rem .6rem; border-bottom: 1px solid #1e293b; }
  .pill { display: inline-block; padding: .1rem .55rem; border-radius: 999px;
         font-size: .75rem; color: #fff; }
  .region-a { background: #2563eb; } .region-b { background: #d97706; }
</style>
</head>
<body>
<header><h1>pgEdge PRA POC — vue depuis <strong>{{ region }}</strong></h1></header>
<main>
  <p class="meta">Node Spock local : <code>{{ node }}</code> ·
     Backend : <code>{{ backend }}</code> ·
     Lignes visibles : {{ messages|length }}</p>
  <form method="post" action="/">
    <input type="text" name="content" placeholder="Votre message…" required>
    <button type="submit">Écrire sur {{ region }}</button>
  </form>
  <table>
    <tr><th>Origine</th><th>Message</th><th>Créé à (UTC)</th><th>ID</th></tr>
    {% for m in messages %}
    <tr>
      <td><span class="pill {{ m['region'] }}">{{ m["region"] }}</span></td>
      <td>{{ m["content"] }}</td>
      <td>{{ m["created_at"] }}</td>
      <td><code>{{ m["id"]|string|truncate(8, True, "") }}</code></td>
    </tr>
    {% endfor %}
  </table>
</main>
</body>
</html>
"""


def get_conn():
    return psycopg.connect(DSN, connect_timeout=3)


def local_node_name(cur) -> str:
    """Nom du node Spock local, avec fallback si la vue n'est pas accessible."""
    try:
        cur.execute(
            "SELECT n.node_name FROM spock.node n "
            "JOIN spock.local_node l ON l.node_id = n.node_id"
        )
        row = cur.fetchone()
        if row:
            return row[0]
    except Exception:
        cur.connection.rollback()
    cur.execute("SELECT coalesce(inet_server_addr()::text, 'local')")
    return cur.fetchone()[0]


def fetch_messages(cur, limit=25):
    cur.execute(
        "SELECT id, region, content, created_at "
        "FROM public.messages ORDER BY created_at DESC LIMIT %s",
        (limit,),
    )
    return [
        {
            "id": r[0],
            "region": r[1],
            "content": r[2],
            "created_at": r[3].astimezone(timezone.utc).strftime("%H:%M:%S.%f")[:-3],
        }
        for r in cur.fetchall()
    ]


@app.route("/", methods=["GET", "POST"])
def index():
    with get_conn() as conn, conn.cursor() as cur:
        if request.method == "POST":
            cur.execute(
                "INSERT INTO public.messages (region, content) VALUES (%s, %s)",
                (REGION, request.form["content"]),
            )
            conn.commit()
        messages = fetch_messages(cur)
        node = local_node_name(cur)
        cur.execute("SELECT current_setting('cluster_name', true)")
        backend = cur.fetchone()[0] or "?"
    return render_template_string(PAGE, region=REGION, node=node,
                                  backend=backend, messages=messages)


@app.route("/api/messages", methods=["GET"])
def api_list():
    with get_conn() as conn, conn.cursor() as cur:
        return jsonify(fetch_messages(cur, limit=100))


@app.route("/api/messages", methods=["POST"])
def api_insert():
    payload = request.get_json(force=True)
    with get_conn() as conn, conn.cursor() as cur:
        cur.execute(
            "INSERT INTO public.messages (region, content) VALUES (%s, %s) "
            "RETURNING id",
            (REGION, payload["content"]),
        )
        new_id = cur.fetchone()[0]
        conn.commit()
    return jsonify({"id": str(new_id), "region": REGION}), 201


@app.route("/healthz")
def healthz():
    try:
        with get_conn() as conn, conn.cursor() as cur:
            cur.execute("SELECT 1")
        return jsonify({"status": "ok", "region": REGION})
    except Exception as exc:  # noqa: BLE001
        return jsonify({"status": "degraded", "error": str(exc)}), 503


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
