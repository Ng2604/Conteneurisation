import os
from flask import Flask, render_template
import psycopg2

app = Flask(__name__)

SERVER_NAME = os.environ.get("SERVER_NAME", "Serveur Web")
DB_HOST = os.environ.get("DB_HOST", "db")
DB_NAME = os.environ.get("DB_NAME", "appdb")
DB_USER = os.environ.get("DB_USER", "appuser")
DB_PASSWORD = os.environ.get("DB_PASSWORD", "apppass")


def get_produits():
    """Interroge la base de données et retourne la liste des produits."""
    try:
        conn = psycopg2.connect(
            host=DB_HOST,
            dbname=DB_NAME,
            user=DB_USER,
            password=DB_PASSWORD,
            connect_timeout=3,
        )
        cur = conn.cursor()
        cur.execute("SELECT id, nom, prix FROM produits ORDER BY id;")
        rows = cur.fetchall()
        cur.close()
        conn.close()
        return rows, None
    except Exception as e:
        return [], str(e)


@app.route("/")
def index():
    produits, error = get_produits()
    return render_template(
        "index.html",
        server_name=SERVER_NAME,
        produits=produits,
        error=error,
    )


@app.route("/health")
def health():
    """Endpoint de supervision simple (utilisé par le load balancer)."""
    return "OK", 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=80)
